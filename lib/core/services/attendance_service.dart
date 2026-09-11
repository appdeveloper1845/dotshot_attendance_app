import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'location_service.dart';
import 'face_recognition_service.dart';

/// Models an attendance log entry matching Firestore schema
class AttendanceRecord {
  final String id;
  final String employeeId;
  final String date; // YYYY-MM-DD
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String workingHours;
  final String status; // 'Working', 'Present', 'Half Day'
  final double? checkInLatitude;
  final double? checkInLongitude;
  final double? checkOutLatitude;
  final double? checkOutLongitude;

  const AttendanceRecord({
    required this.id,
    required this.employeeId,
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.workingHours,
    required this.status,
    this.checkInLatitude,
    this.checkInLongitude,
    this.checkOutLatitude,
    this.checkOutLongitude,
  });

  bool get isCheckedIn => checkInTime != null;
  bool get isCompleted => checkOutTime != null;
  bool get isWorking => isCheckedIn && !isCompleted;

  factory AttendanceRecord.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};

    DateTime? parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    return AttendanceRecord(
      id: doc.id,
      employeeId: data['employeeId']?.toString() ?? '',
      date: data['date']?.toString() ?? '',
      checkInTime: parseTimestamp(data['checkInTime']),
      checkOutTime: parseTimestamp(data['checkOutTime']),
      workingHours: data['workingHours']?.toString() ?? '0h 0m',
      status: data['status']?.toString() ?? 'Working',
      checkInLatitude: (data['checkInLatitude'] as num?)?.toDouble(),
      checkInLongitude: (data['checkInLongitude'] as num?)?.toDouble(),
      checkOutLatitude: (data['checkOutLatitude'] as num?)?.toDouble(),
      checkOutLongitude: (data['checkOutLongitude'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'employeeId': employeeId,
      'date': date,
      'checkInTime': checkInTime != null ? Timestamp.fromDate(checkInTime!) : null,
      'checkOutTime': checkOutTime != null ? Timestamp.fromDate(checkOutTime!) : null,
      'workingHours': workingHours,
      'status': status,
      'checkInLatitude': checkInLatitude,
      'checkInLongitude': checkInLongitude,
      'checkOutLatitude': checkOutLatitude,
      'checkOutLongitude': checkOutLongitude,
    };
  }
}

/// Result of Check-In or Check-Out operations
class AttendanceActionResult {
  final bool success;
  final String message;
  final AttendanceRecord? record;
  final double? matchPercentage;
  final double? distanceMeters;

  const AttendanceActionResult({
    required this.success,
    required this.message,
    this.record,
    this.matchPercentage,
    this.distanceMeters,
  });

  factory AttendanceActionResult.ok({
    required String message,
    AttendanceRecord? record,
    double? matchPercentage,
    double? distanceMeters,
  }) =>
      AttendanceActionResult(
        success: true,
        message: message,
        record: record,
        matchPercentage: matchPercentage,
        distanceMeters: distanceMeters,
      );

  factory AttendanceActionResult.fail({
    required String message,
    AttendanceRecord? record,
    double? matchPercentage,
    double? distanceMeters,
  }) =>
      AttendanceActionResult(
        success: false,
        message: message,
        record: record,
        matchPercentage: matchPercentage,
        distanceMeters: distanceMeters,
      );
}

/// Service implementing Firestore attendance & face verification workflows
class AttendanceService {
  AttendanceService._();
  static final AttendanceService instance = AttendanceService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Working duration requirement: 8 hours for full-day Present
  static const int fullDayRequiredHours = 8;

  /// Generate a date key in standard YYYY-MM-DD format
  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Formatted attendance ID: {employeeId}_{date}
  static String getAttendanceId(String employeeId, String dateKey) {
    return '${employeeId.trim()}_$dateKey';
  }

  /// Get current employee ID, falling back to profile or auth UID
  Future<String> resolveCurrentEmployeeId() async {
    final user = _auth.currentUser;
    if (user == null) return 'EMP001';

    try {
      // 1. Check user profile document in 'users'
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data();
        final empId = data?['employeeId'] ?? data?['empId'];
        if (empId != null && empId.toString().trim().isNotEmpty) {
          return empId.toString().trim();
        }
      }

      // 2. Query users where uid == user.uid
      final query = await _firestore
          .collection('users')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        final empId = data['employeeId'] ?? data['empId'];
        if (empId != null && empId.toString().trim().isNotEmpty) {
          return empId.toString().trim();
        }
      }
    } catch (e) {
      debugPrint('Error resolving employee ID: $e');
    }

    // Default stable employee ID derived from UID
    final suffix = user.uid.length >= 6
        ? user.uid.substring(user.uid.length - 6).toUpperCase()
        : user.uid.toUpperCase();
    return 'EMP-$suffix';
  }

  /// Register or update user face embedding in Firestore
  /// Schema: users/{employeeId} -> { name, employeeId, faceEmbedding, createdAt, uid }
  Future<void> registerFace({
    required String employeeId,
    required String name,
    required List<double> faceEmbedding,
  }) async {
    final currentUid = _auth.currentUser?.uid ?? '';
    final String cleanEmpId = employeeId.trim();

    // 1. Save directly under users/{employeeId}
    await _firestore.collection('users').doc(cleanEmpId).set({
      'name': name.trim(),
      'employeeId': cleanEmpId,
      'faceEmbedding': faceEmbedding,
      'createdAt': FieldValue.serverTimestamp(),
      'uid': currentUid,
    }, SetOptions(merge: true));

    // 2. Also mirror to users/{uid} for existing profile lookups
    if (currentUid.isNotEmpty && currentUid != cleanEmpId) {
      await _firestore.collection('users').doc(currentUid).set({
        'Username': name.trim(),
        'employeeId': cleanEmpId,
        'empId': cleanEmpId,
        'faceEmbedding': faceEmbedding,
        'hasRegisteredFace': true,
      }, SetOptions(merge: true));
    }
  }

  /// Get registered face embedding for an employee
  Future<List<double>?> getRegisteredFaceEmbedding(String employeeId) async {
    final String cleanEmpId = employeeId.trim();

    try {
      // 1. Check doc users/{employeeId}
      final empDoc = await _firestore.collection('users').doc(cleanEmpId).get();
      if (empDoc.exists) {
        final raw = empDoc.data()?['faceEmbedding'];
        final parsed = FaceRecognitionService.parseEmbedding(raw);
        if (parsed.isNotEmpty) return parsed;
      }

      // 2. Check current auth UID doc users/{uid}
      final currentUid = _auth.currentUser?.uid;
      if (currentUid != null) {
        final uidDoc = await _firestore.collection('users').doc(currentUid).get();
        if (uidDoc.exists) {
          final raw = uidDoc.data()?['faceEmbedding'];
          final parsed = FaceRecognitionService.parseEmbedding(raw);
          if (parsed.isNotEmpty) return parsed;
        }
      }
    } catch (e) {
      debugPrint('Error getting registered embedding: $e');
    }

    return null;
  }

  /// Stream of today's attendance record for an employee
  Stream<AttendanceRecord?> watchTodayAttendance(String employeeId) {
    final today = formatDateKey(DateTime.now());
    final attendanceId = getAttendanceId(employeeId, today);

    return _firestore
        .collection('attendance')
        .doc(attendanceId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      return AttendanceRecord.fromFirestore(doc);
    });
  }

  /// Get today's attendance record snapshot
  Future<AttendanceRecord?> getTodayAttendance(String employeeId) async {
    final today = formatDateKey(DateTime.now());
    final attendanceId = getAttendanceId(employeeId, today);

    try {
      final doc = await _firestore.collection('attendance').doc(attendanceId).get();
      if (!doc.exists) return null;
      return AttendanceRecord.fromFirestore(doc);
    } catch (e) {
      debugPrint('Error getting today attendance: $e');
      return null;
    }
  }

  // ===========================================================================
  // CHECK-IN FLOW (Decision Logic):
  // 1. GPS verification -> distance <= 50m
  // 2. Face camera scan -> detect face & generate embedding
  // 3. Face match >= 60%
  // 4. Already checked in check -> Reject if already checked in
  // 5. Save Check-In timestamp to Firestore
  // 6. Status: PRESENT / Working, Start Timer
  // ===========================================================================
  Future<AttendanceActionResult> performCheckIn({
    required String employeeId,
    required List<double> scannedEmbedding,
    LocationCheckResult? precheckedLocation,
  }) async {
    final String cleanEmpId = employeeId.trim();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    // 1. GPS Verification: distance <= 50m
    LocationCheckResult locationResult = precheckedLocation ??
        await LocationService.instance.checkOfficeProximity();

    if (!locationResult.isWithinOffice) {
      return AttendanceActionResult.fail(
        message: locationResult.errorMessage ??
            'GPS Check Failed: You must be within 50m of office to check in.',
        distanceMeters: locationResult.distanceMeters,
      );
    }

    // 2. Fetch registered face embedding
    final registeredEmbedding = await getRegisteredFaceEmbedding(cleanEmpId);
    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      return AttendanceActionResult.fail(
        message:
            'No registered Face ID found for Employee ID: $cleanEmpId. Please register your face first.',
      );
    }

    // 3. Compare face embeddings (Threshold >= 60%)
    final match = FaceRecognitionService.compareEmbeddings(
      scannedEmbedding,
      registeredEmbedding,
    );

    if (!match.isMatch) {
      return AttendanceActionResult.fail(
        message: match.message,
        matchPercentage: match.matchPercentage,
        distanceMeters: locationResult.distanceMeters,
      );
    }

    // 4. Check if already checked in today
    final existingDoc =
        await _firestore.collection('attendance').doc(attendanceId).get();
    if (existingDoc.exists) {
      final record = AttendanceRecord.fromFirestore(existingDoc);
      if (record.isCheckedIn) {
        return AttendanceActionResult.fail(
          message:
              'Already checked in for today at ${_formatTimeOnly(record.checkInTime!)}.',
          record: record,
        );
      }
    }

    // 5. Save Check-In to Firestore
    final checkInTimestamp = FieldValue.serverTimestamp();
    final data = {
      'employeeId': cleanEmpId,
      'date': today,
      'checkInTime': checkInTimestamp,
      'checkOutTime': null,
      'workingHours': '0h 0m',
      'status': 'Working',
      'checkInLatitude': locationResult.latitude,
      'checkInLongitude': locationResult.longitude,
      'checkOutLatitude': null,
      'checkOutLongitude': null,
    };

    await _firestore.collection('attendance').doc(attendanceId).set(
          data,
          SetOptions(merge: true),
        );

    final updatedRecord = AttendanceRecord(
      id: attendanceId,
      employeeId: cleanEmpId,
      date: today,
      checkInTime: DateTime.now(),
      checkOutTime: null,
      workingHours: '0h 0m',
      status: 'Working',
      checkInLatitude: locationResult.latitude,
      checkInLongitude: locationResult.longitude,
    );

    return AttendanceActionResult.ok(
      message: 'Check-In Successful! Face verified (${match.matchPercentage.toStringAsFixed(1)}%) within office perimeter.',
      record: updatedRecord,
      matchPercentage: match.matchPercentage,
      distanceMeters: locationResult.distanceMeters,
    );
  }

  // ===========================================================================
  // CHECK-OUT FLOW (Decision Logic):
  // 1. Face scan -> match >= 60%
  // 2. GPS verification -> distance <= 50m
  // 3. Save check-out timestamp
  // 4. Stop timer
  // 5. Calculate total working hours reliably from Firebase timestamps
  //    >= 8h -> PRESENT
  //    < 8h  -> HALF DAY
  // 6. Day Completed
  // ===========================================================================
  Future<AttendanceActionResult> performCheckOut({
    required String employeeId,
    required List<double> scannedEmbedding,
    LocationCheckResult? precheckedLocation,
  }) async {
    final String cleanEmpId = employeeId.trim();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    // 1. Verify face scan (Threshold >= 60%)
    final registeredEmbedding = await getRegisteredFaceEmbedding(cleanEmpId);
    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      return AttendanceActionResult.fail(
        message: 'No registered Face ID found for Employee ID: $cleanEmpId.',
      );
    }

    final match = FaceRecognitionService.compareEmbeddings(
      scannedEmbedding,
      registeredEmbedding,
    );

    if (!match.isMatch) {
      return AttendanceActionResult.fail(
        message: match.message,
        matchPercentage: match.matchPercentage,
      );
    }

    // 2. GPS verification: distance <= 50m
    LocationCheckResult locationResult = precheckedLocation ??
        await LocationService.instance.checkOfficeProximity();

    if (!locationResult.isWithinOffice) {
      return AttendanceActionResult.fail(
        message: locationResult.errorMessage ??
            'GPS Check Failed: You must be within 50m of office to check out.',
        distanceMeters: locationResult.distanceMeters,
        matchPercentage: match.matchPercentage,
      );
    }

    // 3. Fetch active attendance record to get checkInTime
    final doc =
        await _firestore.collection('attendance').doc(attendanceId).get();
    if (!doc.exists) {
      return AttendanceActionResult.fail(
        message: 'No check-in record found for today ($today). Cannot check out.',
      );
    }

    final existingRecord = AttendanceRecord.fromFirestore(doc);
    if (existingRecord.checkInTime == null) {
      return AttendanceActionResult.fail(
        message: 'No valid check-in time recorded for today.',
      );
    }

    // 4. Calculate total working hours reliably from timestamps
    final DateTime checkInTime = existingRecord.checkInTime!;
    final DateTime checkOutTime = DateTime.now();
    final Duration duration = checkOutTime.difference(checkInTime);

    final int totalMinutes = duration.inMinutes > 0 ? duration.inMinutes : 0;
    final int hours = totalMinutes ~/ 60;
    final int minutes = totalMinutes % 60;
    final String workingHoursStr = '${hours}h ${minutes}m';

    // Target is 8 hours for full-day Present
    final bool isFullDay = duration.inHours >= fullDayRequiredHours;
    final String finalStatus = isFullDay ? 'Present' : 'Half Day';

    // 5. Update Firestore record
    await _firestore.collection('attendance').doc(attendanceId).update({
      'checkOutTime': FieldValue.serverTimestamp(),
      'workingHours': workingHoursStr,
      'status': finalStatus,
      'checkOutLatitude': locationResult.latitude,
      'checkOutLongitude': locationResult.longitude,
    });

    final updatedRecord = AttendanceRecord(
      id: attendanceId,
      employeeId: cleanEmpId,
      date: today,
      checkInTime: checkInTime,
      checkOutTime: checkOutTime,
      workingHours: workingHoursStr,
      status: finalStatus,
      checkInLatitude: existingRecord.checkInLatitude,
      checkInLongitude: existingRecord.checkInLongitude,
      checkOutLatitude: locationResult.latitude,
      checkOutLongitude: locationResult.longitude,
    );

    return AttendanceActionResult.ok(
      message:
          'Check-Out Complete: $workingHoursStr worked ($finalStatus). Day Completed!',
      record: updatedRecord,
      matchPercentage: match.matchPercentage,
      distanceMeters: locationResult.distanceMeters,
    );
  }

  /// Stream date-wise attendance records for history
  Stream<List<AttendanceRecord>> watchAttendanceHistory(String employeeId) {
    final String cleanEmpId = employeeId.trim();

    return _firestore
        .collection('attendance')
        .where('employeeId', isEqualTo: cleanEmpId)
        .snapshots()
        .map((snapshot) {
      final records = snapshot.docs
          .map((doc) => AttendanceRecord.fromFirestore(doc))
          .toList();

      // Sort descending by date / checkInTime
      records.sort((a, b) {
        if (a.checkInTime != null && b.checkInTime != null) {
          return b.checkInTime!.compareTo(a.checkInTime!);
        }
        return b.date.compareTo(a.date);
      });

      return records;
    });
  }

  static String _formatTimeOnly(DateTime dt) {
    final hour = dt.hour > 12
        ? dt.hour - 12
        : dt.hour == 0
            ? 12
            : dt.hour;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }
}
