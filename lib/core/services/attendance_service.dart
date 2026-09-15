import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../utils/attendance_rules.dart';
import 'location_service.dart';
import 'face_recognition_service.dart';

/// Represents a discrete break interval during the work day.
class BreakRecord {
  final DateTime startTime;
  final DateTime? endTime;

  const BreakRecord({
    required this.startTime,
    this.endTime,
  });

  bool get isOngoing => endTime == null;

  Duration get duration {
    final end = endTime ?? DateTime.now();
    final diff = end.difference(startTime);
    return diff.isNegative ? Duration.zero : diff;
  }

  String get formattedDuration {
    final d = duration;
    final m = d.inMinutes;
    if (m < 1) return '< 1m';
    final h = m ~/ 60;
    final remM = m % 60;
    if (h == 0) return '${remM}m';
    return '${h}h ${remM}m';
  }

  Map<String, dynamic> toMap() {
    return {
      'startTime': Timestamp.fromDate(startTime),
      'endTime': endTime != null ? Timestamp.fromDate(endTime!) : null,
    };
  }

  factory BreakRecord.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    return BreakRecord(
      startTime: parseDate(map['startTime']) ?? DateTime.now(),
      endTime: parseDate(map['endTime']),
    );
  }
}

/// Models an attendance log entry matching Firestore schema
class AttendanceRecord {
  final String id;
  final String? uid;
  final String employeeId;
  final String date; // YYYY-MM-DD
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String workingHours;
  final String status; // 'Working', 'FULL DAY', 'HALF DAY', 'Leave'
  final double? checkInLatitude;
  final double? checkInLongitude;
  final double? checkOutLatitude;
  final double? checkOutLongitude;
  final List<BreakRecord> breaks;
  final bool isOnBreak;
  final int breakMinutes;
  final int totalBreakMinutes;
  final int standardWorkingMinutes;
  final int extraTimeMinutes;
  final String extraTime;
  final String officeStartTime;
  final String officeEndTime;
  final DateTime? lastBreakStart;
  final DateTime? lastBreakEnd;
  final String? leaveType;
  final String? leaveReason;
  final String? leaveStatus;

  const AttendanceRecord({
    required this.id,
    this.uid,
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
    this.breaks = const [],
    this.isOnBreak = false,
    this.breakMinutes = 0,
    this.totalBreakMinutes = 0,
    this.standardWorkingMinutes = AttendanceRules.standardWorkingMinutes,
    this.extraTimeMinutes = 0,
    this.extraTime = '+00h 00m',
    this.officeStartTime = '10:30 AM',
    this.officeEndTime = '06:30 PM',
    this.lastBreakStart,
    this.lastBreakEnd,
    this.leaveType,
    this.leaveReason,
    this.leaveStatus,
  });

  bool get isCheckedIn => checkInTime != null;
  bool get isCompleted => checkOutTime != null;
  bool get isWorking => isCheckedIn && !isCompleted;
  bool get isLeave => status.toLowerCase() == 'leave';

  /// Total sum of all break durations taken today
  Duration get totalBreakDuration {
    int totalMs = 0;
    for (final b in breaks) {
      totalMs += b.duration.inMilliseconds;
    }
    return Duration(milliseconds: totalMs);
  }

  /// Net working duration after subtracting all break durations
  Duration get effectiveWorkingDuration {
    if (checkInTime == null) return Duration.zero;
    return AttendanceRules.calculateWorkingDuration(
      checkInTime: checkInTime!,
      checkOutTime: checkOutTime,
      totalBreakDuration: totalBreakDuration,
    );
  }

  BreakRecord? get currentActiveBreak =>
      breaks.where((b) => b.isOngoing).firstOrNull;

  /// Total break minutes taken
  int get actualBreakMinutes => totalBreakDuration.inMinutes;

  /// Extra break minutes beyond allowed 45 minutes
  int get extraBreakMinutes =>
      (actualBreakMinutes - AttendanceRules.allowedBreakMinutes).clamp(0, 99999);

  /// Extra break duration beyond 45 minutes
  Duration get extraBreakDuration => Duration(minutes: extraBreakMinutes);

  /// Overtime duration worked after 06:30 PM
  Duration get overtimeDuration {
    if (checkOutTime != null) {
      return AttendanceRules.calculateOvertime(checkOutTime!);
    }
    if (checkInTime != null) {
      return AttendanceRules.calculateOngoingOvertime();
    }
    return Duration(minutes: extraTimeMinutes);
  }

  /// Formatted overtime string, e.g. "+00h 15m" or "+01h 00m"
  String get formattedOvertime => AttendanceRules.formatOvertime(overtimeDuration);

  /// Whether attendance satisfies full day requirements
  bool get isFullDay =>
      status.toUpperCase() == AttendanceRules.statusFullDay ||
      status.toLowerCase() == 'present';

  /// Whether attendance resulted in half day
  bool get isHalfDay => status.toUpperCase() == AttendanceRules.statusHalfDay;

  /// Formatted working hours vs standard 8 hours slash display: "07h 30m / 08h 00m"
  String get slashWorkingTimeDisplay {
    final workStr = AttendanceRules.formatDurationHoursMinutes(effectiveWorkingDuration);
    return '$workStr / ${AttendanceRules.standardShiftFormatted}';
  }

  factory AttendanceRecord.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};

    DateTime? parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    final rawBreaks = data['breaks'] ?? data['breakSessions'];
    final List<BreakRecord> parsedBreaks = [];
    if (rawBreaks is List) {
      for (final item in rawBreaks) {
        if (item is Map<String, dynamic>) {
          parsedBreaks.add(BreakRecord.fromMap(item));
        } else if (item is Map) {
          parsedBreaks.add(BreakRecord.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }

    final bool isOnBreak = data['isOnBreak'] == true ||
        parsedBreaks.any((b) => b.isOngoing);

    final int computedBreakMinutes = parsedBreaks.fold<int>(
      0,
      (total, b) => total + b.duration.inMinutes,
    );

    final int breakMins = (data['breakMinutes'] as num?)?.toInt() ??
        (data['totalBreakMinutes'] as num?)?.toInt() ??
        computedBreakMinutes;

    final int totalBreakMins = (data['totalBreakMinutes'] as num?)?.toInt() ??
        (data['breakMinutes'] as num?)?.toInt() ??
        computedBreakMinutes;

    final DateTime? checkIn = parseTimestamp(data['checkInTime']);
    final DateTime? checkOut = parseTimestamp(data['checkOutTime']);

    // Extra / Overtime calculation fallback
    final int overtimeMins = (data['extraTimeMinutes'] as num?)?.toInt() ??
        (data['overtimeMinutes'] as num?)?.toInt() ??
        (checkOut != null ? AttendanceRules.calculateOvertime(checkOut).inMinutes : 0);

    final String overtimeStr = data['extraTime']?.toString() ??
        data['overtime']?.toString() ??
        AttendanceRules.formatOvertime(Duration(minutes: overtimeMins));

    final String rawStatus = data['status']?.toString() ?? 'Working';
    final String resolvedStatus;
    if (rawStatus.toLowerCase() == 'leave') {
      resolvedStatus = AttendanceRules.statusLeave;
    } else if (checkOut != null && checkIn != null) {
      resolvedStatus = AttendanceRules.calculateFinalStatus(
        checkInTime: checkIn,
        checkOutTime: checkOut,
      );
    } else {
      resolvedStatus = AttendanceRules.normalizeStatus(rawStatus);
    }

    return AttendanceRecord(
      id: doc.id,
      uid: data['uid']?.toString(),
      employeeId: data['employeeId']?.toString() ?? '',
      date: data['date']?.toString() ?? '',
      checkInTime: checkIn,
      checkOutTime: checkOut,
      workingHours: data['workingHours']?.toString() ?? '0h 0m',
      status: resolvedStatus,
      checkInLatitude: (data['checkInLatitude'] as num?)?.toDouble(),
      checkInLongitude: (data['checkInLongitude'] as num?)?.toDouble(),
      checkOutLatitude: (data['checkOutLatitude'] as num?)?.toDouble(),
      checkOutLongitude: (data['checkOutLongitude'] as num?)?.toDouble(),
      breaks: parsedBreaks,
      isOnBreak: isOnBreak,
      breakMinutes: breakMins,
      totalBreakMinutes: totalBreakMins,
      standardWorkingMinutes: (data['standardWorkingMinutes'] as num?)?.toInt() ??
          AttendanceRules.standardWorkingMinutes,
      extraTimeMinutes: overtimeMins,
      extraTime: overtimeStr,
      officeStartTime: data['officeStartTime']?.toString() ?? '10:30 AM',
      officeEndTime: data['officeEndTime']?.toString() ?? '06:30 PM',
      lastBreakStart: parseTimestamp(data['lastBreakStart']),
      lastBreakEnd: parseTimestamp(data['lastBreakEnd']),
      leaveType: data['leaveType']?.toString(),
      leaveReason: data['leaveReason']?.toString(),
      leaveStatus: data['leaveStatus']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (uid != null) 'uid': uid,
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
      'breaks': breaks.map((b) => b.toMap()).toList(),
      'breakSessions': breaks.map((b) => b.toMap()).toList(),
      'isOnBreak': isOnBreak,
      'breakMinutes': breakMinutes,
      'totalBreakMinutes': totalBreakMinutes,
      'standardWorkingMinutes': standardWorkingMinutes,
      'extraTimeMinutes': extraTimeMinutes,
      'extraTime': extraTime,
      'officeStartTime': officeStartTime,
      'officeEndTime': officeEndTime,
      'lastBreakStart': lastBreakStart != null ? Timestamp.fromDate(lastBreakStart!) : null,
      'lastBreakEnd': lastBreakEnd != null ? Timestamp.fromDate(lastBreakEnd!) : null,
      'leaveType': leaveType,
      'leaveReason': leaveReason,
      'leaveStatus': leaveStatus,
    };
  }
}


/// Represents an employee leave request linked to a date
class LeaveRequest {
  final String id;
  final String employeeId;
  final String date; // YYYY-MM-DD
  final String leaveType; // 'Casual Leave', 'Sick Leave', 'Emergency Leave', 'Half Day Leave'
  final String reason;
  final String status; // 'Pending', 'Approved', 'Rejected'
  final DateTime appliedAt;
  final DateTime? updatedAt;

  const LeaveRequest({
    required this.id,
    required this.employeeId,
    required this.date,
    required this.leaveType,
    required this.reason,
    required this.status,
    required this.appliedAt,
    this.updatedAt,
  });

  factory LeaveRequest.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};

    DateTime parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    return LeaveRequest(
      id: doc.id,
      employeeId: data['employeeId']?.toString() ?? '',
      date: data['date']?.toString() ?? '',
      leaveType: data['leaveType']?.toString() ?? 'Casual Leave',
      reason: data['reason']?.toString() ?? '',
      status: data['status']?.toString() ?? 'Pending',
      appliedAt: parseTimestamp(data['appliedAt'] ?? data['createdAt']),
      updatedAt: data['updatedAt'] != null ? parseTimestamp(data['updatedAt']) : null,
    );
  }

  LeaveRequest copyWith({
    String? id,
    String? employeeId,
    String? date,
    String? leaveType,
    String? reason,
    String? status,
    DateTime? appliedAt,
    DateTime? updatedAt,
  }) {
    return LeaveRequest(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      date: date ?? this.date,
      leaveType: leaveType ?? this.leaveType,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      appliedAt: appliedAt ?? this.appliedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'employeeId': employeeId,
      'date': date,
      'leaveType': leaveType,
      'reason': reason,
      'status': status,
      'appliedAt': Timestamp.fromDate(appliedAt),
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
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

  /// Register or update user face embedding in Firestore, securely locked to currentUser.uid.
  /// Enforces cross-account uniqueness: A face already registered by another user cannot be registered.
  Future<void> registerFace({
    required String employeeId,
    required String name,
    required List<double> faceEmbedding,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception(
        'No authenticated user found. You must be logged in to register face biometrics.',
      );
    }

    final currentUid = user.uid;
    final String cleanEmpId = employeeId.trim();

    // 1. Cross-Account Uniqueness Check:
    // Ensure this face does not match any other user account's registered face (threshold >= 60%)
    try {
      final usersSnapshot = await _firestore.collection('users').get();
      for (final doc in usersSnapshot.docs) {
        final data = doc.data();
        final docUid = data['uid']?.toString() ?? doc.id;
        // Skip current user's own profile doc or employee ID mirror doc
        if (docUid == currentUid || doc.id == currentUid) continue;

        final rawEmbedding = data['faceEmbedding'];
        if (rawEmbedding != null) {
          final otherEmbedding = FaceRecognitionService.parseEmbedding(rawEmbedding);
          if (otherEmbedding.isNotEmpty) {
            final similarity = FaceRecognitionService.computeCosineSimilarity(
              faceEmbedding,
              otherEmbedding,
            );
            if (similarity >= FaceRecognitionService.matchThreshold) {
              final otherName = data['Username'] ?? data['name'] ?? 'another account';
              throw Exception(
                'Face registration rejected: This face is already registered to another user account ($otherName). Each user must register their own unique face.',
              );
            }
          }
        }
      }
    } catch (e) {
      if (e.toString().contains('Face registration rejected')) {
        rethrow;
      }
      debugPrint('Warning during face uniqueness check: $e');
    }

    // 2. Save directly under users/{currentUid} as the primary canonical source of truth
    await _firestore.collection('users').doc(currentUid).set({
      'Username': name.trim(),
      'name': name.trim(),
      'employeeId': cleanEmpId,
      'empId': cleanEmpId,
      'faceEmbedding': faceEmbedding,
      'hasRegisteredFace': true,
      'faceRegisteredAt': FieldValue.serverTimestamp(),
      'uid': currentUid,
    }, SetOptions(merge: true));

    // 3. Mirror under users/{employeeId} only if not conflicting with another user
    if (cleanEmpId.isNotEmpty && cleanEmpId != currentUid) {
      try {
        final empDoc = await _firestore.collection('users').doc(cleanEmpId).get();
        final existingUid = empDoc.data()?['uid']?.toString();
        if (!empDoc.exists || existingUid == null || existingUid == currentUid) {
          await _firestore.collection('users').doc(cleanEmpId).set({
            'Username': name.trim(),
            'name': name.trim(),
            'employeeId': cleanEmpId,
            'faceEmbedding': faceEmbedding,
            'hasRegisteredFace': true,
            'faceRegisteredAt': FieldValue.serverTimestamp(),
            'uid': currentUid,
          }, SetOptions(merge: true));
        }
      } catch (e) {
        debugPrint('Warning updating employee mirror doc: $e');
      }
    }
  }

  /// Get registered face embedding strictly bound to the currently logged-in user account.
  /// Prevents reading another user's face embedding.
  Future<List<double>?> getRegisteredFaceEmbedding([String? employeeId]) async {
    final currentUid = _auth.currentUser?.uid;

    try {
      // 1. Primary canonical source of truth: currently authenticated user doc users/{currentUid}
      if (currentUid != null) {
        final uidDoc = await _firestore.collection('users').doc(currentUid).get();
        if (uidDoc.exists) {
          final raw = uidDoc.data()?['faceEmbedding'];
          final parsed = FaceRecognitionService.parseEmbedding(raw);
          if (parsed.isNotEmpty) return parsed;
        }
      }

      // 2. Verified fallback: users/{employeeId}, only if document belongs to current user
      final String cleanEmpId = (employeeId ?? '').trim();
      if (cleanEmpId.isNotEmpty) {
        final empDoc = await _firestore.collection('users').doc(cleanEmpId).get();
        if (empDoc.exists) {
          final docUid = empDoc.data()?['uid']?.toString();
          // Security verification: NEVER load another user's face data
          if (currentUid == null || docUid == null || docUid == currentUid) {
            final raw = empDoc.data()?['faceEmbedding'];
            final parsed = FaceRecognitionService.parseEmbedding(raw);
            if (parsed.isNotEmpty) return parsed;
          }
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
    final user = _auth.currentUser;
    if (user == null) {
      return AttendanceActionResult.fail(
        message: 'Authentication required. Please log in to your account.',
      );
    }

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

    // 2. Fetch registered face embedding strictly bound to current user
    final registeredEmbedding = await getRegisteredFaceEmbedding(cleanEmpId);
    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      return AttendanceActionResult.fail(
        message:
            'No registered Face ID found for your account (${user.email ?? cleanEmpId}). Please register your face first.',
      );
    }

    // 3. Compare face embeddings (Threshold >= 60%)
    final match = FaceRecognitionService.compareEmbeddings(
      scannedEmbedding,
      registeredEmbedding,
    );

    if (!match.isMatch) {
      return AttendanceActionResult.fail(
        message:
            'Face Authentication Rejected: Detected face does not match the logged-in user account (${match.matchPercentage.toStringAsFixed(1)}% match, minimum 60% required).',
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

    // 5. Save Check-In to Firestore with current user UID
    final checkInTimestamp = FieldValue.serverTimestamp();
    final DateTime checkInNow = DateTime.now();
    final data = {
      'uid': user.uid,
      'employeeId': cleanEmpId,
      'date': today,
      'checkInTime': checkInTimestamp,
      'checkOutTime': null,
      'workingHours': '0h 0m',
      'status': AttendanceRules.statusWorking,
      'checkInLatitude': locationResult.latitude,
      'checkInLongitude': locationResult.longitude,
      'checkOutLatitude': null,
      'checkOutLongitude': null,
      'breaks': [],
      'breakSessions': [],
      'isOnBreak': false,
      'officeStartTime': '10:30 AM',
      'officeEndTime': '06:30 PM',
      'standardWorkingMinutes': AttendanceRules.standardWorkingMinutes,
      'breakMinutes': 0,
      'totalBreakMinutes': 0,
      'extraTimeMinutes': 0,
      'extraTime': '+00h 00m',
      'lastBreakStart': null,
      'lastBreakEnd': null,
    };

    await _firestore.collection('attendance').doc(attendanceId).set(
          data,
          SetOptions(merge: true),
        );

    final updatedRecord = AttendanceRecord(
      id: attendanceId,
      uid: user.uid,
      employeeId: cleanEmpId,
      date: today,
      checkInTime: checkInNow,
      checkOutTime: null,
      workingHours: '0h 0m',
      status: AttendanceRules.statusWorking,
      checkInLatitude: locationResult.latitude,
      checkInLongitude: locationResult.longitude,
      breaks: const [],
      isOnBreak: false,
      breakMinutes: 0,
      totalBreakMinutes: 0,
      standardWorkingMinutes: AttendanceRules.standardWorkingMinutes,
      extraTimeMinutes: 0,
      extraTime: '+00h 00m',
      officeStartTime: '10:30 AM',
      officeEndTime: '06:30 PM',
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
    final user = _auth.currentUser;
    if (user == null) {
      return AttendanceActionResult.fail(
        message: 'Authentication required. Please log in to your account.',
      );
    }

    final String cleanEmpId = employeeId.trim();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    // 1. Verify face scan strictly bound to current user (Threshold >= 60%)
    final registeredEmbedding = await getRegisteredFaceEmbedding(cleanEmpId);
    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      return AttendanceActionResult.fail(
        message: 'No registered Face ID found for your account (${user.email ?? cleanEmpId}).',
      );
    }

    final match = FaceRecognitionService.compareEmbeddings(
      scannedEmbedding,
      registeredEmbedding,
    );

    if (!match.isMatch) {
      return AttendanceActionResult.fail(
        message:
            'Face Authentication Rejected: Detected face does not match the logged-in user account (${match.matchPercentage.toStringAsFixed(1)}% match, minimum 60% required).',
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
    if (existingRecord.uid != null && existingRecord.uid != user.uid) {
      return AttendanceActionResult.fail(
        message: 'Unauthorized: This attendance record belongs to another user account.',
      );
    }
    if (existingRecord.checkInTime == null) {
      return AttendanceActionResult.fail(
        message: 'No valid check-in time recorded for today.',
      );
    }

    // 4. Calculate total working hours reliably from timestamps deducting breaks
    final DateTime checkInTime = existingRecord.checkInTime!;
    final DateTime checkOutTime = DateTime.now();

    // Close any active break upon checkout
    final updatedBreaks = <BreakRecord>[];
    for (final b in existingRecord.breaks) {
      if (b.isOngoing) {
        updatedBreaks.add(BreakRecord(startTime: b.startTime, endTime: checkOutTime));
      } else {
        updatedBreaks.add(b);
      }
    }

    int totalBreakMs = 0;
    for (final b in updatedBreaks) {
      totalBreakMs += b.duration.inMilliseconds;
    }
    final Duration totalBreakDuration = Duration(milliseconds: totalBreakMs);
    final int totalBreakMinutes = totalBreakDuration.inMinutes;

    // Net actual working duration
    final Duration finalWorkDuration = AttendanceRules.calculateWorkingDuration(
      checkInTime: checkInTime,
      checkOutTime: checkOutTime,
      totalBreakDuration: totalBreakDuration,
    );
    final String workingHoursStr = AttendanceRules.formatDurationHoursMinutes(finalWorkDuration);

    // Final status using centralized rules:
    // Check-In <= 10:50 AM AND Check-Out >= 06:30 PM -> FULL DAY
    // If either condition fails -> HALF DAY
    final String finalStatus = AttendanceRules.calculateFinalStatus(
      checkInTime: checkInTime,
      checkOutTime: checkOutTime,
    );

    // Overtime calculated strictly after 06:30 PM
    final Duration overtime = AttendanceRules.calculateOvertime(checkOutTime);
    final String overtimeStr = AttendanceRules.formatOvertime(overtime);

    // 5. Update Firestore record
    await _firestore.collection('attendance').doc(attendanceId).update({
      'uid': user.uid,
      'checkOutTime': FieldValue.serverTimestamp(),
      'workingHours': workingHoursStr,
      'status': finalStatus,
      'isOnBreak': false,
      'breakMinutes': totalBreakMinutes,
      'totalBreakMinutes': totalBreakMinutes,
      'extraTimeMinutes': overtime.inMinutes,
      'extraTime': overtimeStr,
      'officeStartTime': '10:30 AM',
      'officeEndTime': '06:30 PM',
      'standardWorkingMinutes': AttendanceRules.standardWorkingMinutes,
      'breaks': updatedBreaks.map((b) => b.toMap()).toList(),
      'breakSessions': updatedBreaks.map((b) => b.toMap()).toList(),
      'checkOutLatitude': locationResult.latitude,
      'checkOutLongitude': locationResult.longitude,
    });

    final updatedRecord = AttendanceRecord(
      id: attendanceId,
      uid: user.uid,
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
      breaks: updatedBreaks,
      isOnBreak: false,
      breakMinutes: totalBreakMinutes,
      totalBreakMinutes: totalBreakMinutes,
      standardWorkingMinutes: AttendanceRules.standardWorkingMinutes,
      extraTimeMinutes: overtime.inMinutes,
      extraTime: overtimeStr,
      officeStartTime: '10:30 AM',
      officeEndTime: '06:30 PM',
    );

    final String overtimeSummary = overtime.inMinutes > 0 ? ' • Overtime: $overtimeStr' : '';
    return AttendanceActionResult.ok(
      message:
          'Check-Out Complete: $workingHoursStr worked ($finalStatus)$overtimeSummary. Day Completed!',
      record: updatedRecord,
      matchPercentage: match.matchPercentage,
      distanceMeters: locationResult.distanceMeters,
    );
  }

  /// Start a new break session for today's attendance record
  Future<AttendanceActionResult> startBreak(String employeeId) async {
    final String cleanEmpId = employeeId.trim();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    try {
      final docRef = _firestore.collection('attendance').doc(attendanceId);
      final doc = await docRef.get();
      if (!doc.exists) {
        return AttendanceActionResult.fail(
          message: 'Cannot start break without checking in first.',
        );
      }

      final record = AttendanceRecord.fromFirestore(doc);
      if (record.isCompleted) {
        return AttendanceActionResult.fail(
          message: 'Workday is already completed. Cannot take break.',
        );
      }

      if (record.isOnBreak) {
        return AttendanceActionResult.ok(
          message: 'Already on break.',
          record: record,
        );
      }

      final now = DateTime.now();
      final updatedBreaks = List<BreakRecord>.from(record.breaks)
        ..add(BreakRecord(startTime: now, endTime: null));

      await docRef.update({
        'isOnBreak': true,
        'lastBreakStart': Timestamp.fromDate(now),
        'breaks': updatedBreaks.map((b) => b.toMap()).toList(),
        'breakSessions': updatedBreaks.map((b) => b.toMap()).toList(),
      });

      final updatedRecord = AttendanceRecord(
        id: attendanceId,
        uid: record.uid,
        employeeId: cleanEmpId,
        date: today,
        checkInTime: record.checkInTime,
        checkOutTime: null,
        workingHours: record.workingHours,
        status: record.status,
        checkInLatitude: record.checkInLatitude,
        checkInLongitude: record.checkInLongitude,
        breaks: updatedBreaks,
        isOnBreak: true,
        breakMinutes: record.breakMinutes,
        totalBreakMinutes: record.totalBreakMinutes,
        standardWorkingMinutes: record.standardWorkingMinutes,
        extraTimeMinutes: record.extraTimeMinutes,
        extraTime: record.extraTime,
        officeStartTime: record.officeStartTime,
        officeEndTime: record.officeEndTime,
        lastBreakStart: now,
        lastBreakEnd: record.lastBreakEnd,
      );

      return AttendanceActionResult.ok(
        message: 'Break started at ${_formatTime(now)}.',
        record: updatedRecord,
      );
    } catch (e) {
      debugPrint('Error starting break: $e');
      return AttendanceActionResult.fail(message: 'Failed to start break: $e');
    }
  }

  /// Resume from an ongoing break session
  Future<AttendanceActionResult> resumeFromBreak(String employeeId) async {
    final String cleanEmpId = employeeId.trim();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    try {
      final docRef = _firestore.collection('attendance').doc(attendanceId);
      final doc = await docRef.get();
      if (!doc.exists) {
        return AttendanceActionResult.fail(
          message: 'No active attendance record found.',
        );
      }

      final record = AttendanceRecord.fromFirestore(doc);
      if (!record.isOnBreak && record.currentActiveBreak == null) {
        return AttendanceActionResult.ok(
          message: 'You are not currently on break.',
          record: record,
        );
      }

      final now = DateTime.now();
      final updatedBreaks = <BreakRecord>[];
      Duration lastBreakDuration = Duration.zero;

      for (final b in record.breaks) {
        if (b.isOngoing) {
          final closed = BreakRecord(startTime: b.startTime, endTime: now);
          lastBreakDuration = closed.duration;
          updatedBreaks.add(closed);
        } else {
          updatedBreaks.add(b);
        }
      }

      int totalBreakMs = 0;
      for (final b in updatedBreaks) {
        totalBreakMs += b.duration.inMilliseconds;
      }
      final int totalBreakMinutes = (totalBreakMs / (60 * 1000)).round();

      await docRef.update({
        'isOnBreak': false,
        'lastBreakEnd': Timestamp.fromDate(now),
        'breakMinutes': totalBreakMinutes,
        'totalBreakMinutes': totalBreakMinutes,
        'breaks': updatedBreaks.map((b) => b.toMap()).toList(),
        'breakSessions': updatedBreaks.map((b) => b.toMap()).toList(),
      });

      final updatedRecord = AttendanceRecord(
        id: attendanceId,
        uid: record.uid,
        employeeId: cleanEmpId,
        date: today,
        checkInTime: record.checkInTime,
        checkOutTime: null,
        workingHours: record.workingHours,
        status: record.status,
        checkInLatitude: record.checkInLatitude,
        checkInLongitude: record.checkInLongitude,
        breaks: updatedBreaks,
        isOnBreak: false,
        breakMinutes: totalBreakMinutes,
        totalBreakMinutes: totalBreakMinutes,
        standardWorkingMinutes: record.standardWorkingMinutes,
        extraTimeMinutes: record.extraTimeMinutes,
        extraTime: record.extraTime,
        officeStartTime: record.officeStartTime,
        officeEndTime: record.officeEndTime,
        lastBreakStart: record.lastBreakStart,
        lastBreakEnd: now,
      );

      final minutes = lastBreakDuration.inMinutes;
      final durStr = minutes < 1 ? '< 1m' : '${minutes}m';
      return AttendanceActionResult.ok(
        message: 'Resumed work! Break was $durStr.',
        record: updatedRecord,
      );
    } catch (e) {
      debugPrint('Error resuming from break: $e');
      return AttendanceActionResult.fail(message: 'Failed to resume from break: $e');
    }
  }

  String _formatTime(DateTime time) {
    final hour = time.hour > 12
        ? time.hour - 12
        : (time.hour == 0 ? 12 : time.hour);
    final min = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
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

  /// Submit a leave request for a specific date and employee.
  /// Generates a unique document ID so multiple leave requests/messages can be saved for the same date.
  Future<AttendanceActionResult> submitLeaveRequest({
    required String employeeId,
    required String date, // YYYY-MM-DD
    required String leaveType,
    required String reason,
  }) async {
    final cleanEmpId = employeeId.trim();
    final cleanDate = date.trim();
    final attendanceId = getAttendanceId(cleanEmpId, cleanDate);

    try {
      final user = _auth.currentUser;

      // 1. Generate unique request ID so multiple requests/messages can be saved separately for the same date
      final docRef = _firestore.collection('leave_requests').doc();
      await docRef.set({
        'employeeId': cleanEmpId,
        'date': cleanDate,
        'leaveType': leaveType,
        'reason': reason.trim(),
        'status': 'Pending',
        'appliedAt': FieldValue.serverTimestamp(),
        'userId': user?.uid ?? '',
      });

      // 2. Also register in 'attendance' collection so calendar & attendance queries see this day marked as Leave
      final attendanceDoc =
          await _firestore.collection('attendance').doc(attendanceId).get();

      if (!attendanceDoc.exists) {
        await _firestore.collection('attendance').doc(attendanceId).set({
          'employeeId': cleanEmpId,
          'date': cleanDate,
          'status': 'Leave',
          'leaveType': leaveType,
          'leaveReason': reason.trim(),
          'leaveStatus': 'Pending',
          'workingHours': '0h 0m',
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else {
        // If already exists, update status to Leave if not already Present
        final currentStatus =
            attendanceDoc.data()?['status']?.toString().toLowerCase();
        if (currentStatus != 'present') {
          await _firestore.collection('attendance').doc(attendanceId).set({
            'status': 'Leave',
            'leaveType': leaveType,
            'leaveReason': reason.trim(),
            'leaveStatus': 'Pending',
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }

      return AttendanceActionResult.ok(
        message: 'Leave request for $cleanDate submitted successfully!',
      );
    } catch (e) {
      debugPrint('Error submitting leave request: $e');
      return AttendanceActionResult.fail(
        message: 'Failed to submit leave request: $e',
      );
    }
  }

  /// Update an existing leave request message or type
  Future<AttendanceActionResult> updateLeaveRequest({
    required String requestId,
    required String employeeId,
    required String date,
    required String leaveType,
    required String reason,
  }) async {
    final cleanEmpId = employeeId.trim();
    final cleanDate = date.trim();
    final attendanceId = getAttendanceId(cleanEmpId, cleanDate);

    try {
      // 1. Update the specific leave request document
      await _firestore.collection('leave_requests').doc(requestId).update({
        'leaveType': leaveType,
        'reason': reason.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 2. Also update attendance doc summary if it exists
      final attendanceDoc =
          await _firestore.collection('attendance').doc(attendanceId).get();
      if (attendanceDoc.exists) {
        await _firestore.collection('attendance').doc(attendanceId).set({
          'leaveType': leaveType,
          'leaveReason': reason.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      return AttendanceActionResult.ok(
        message: 'Leave request updated successfully!',
      );
    } catch (e) {
      debugPrint('Error updating leave request: $e');
      return AttendanceActionResult.fail(
        message: 'Failed to update leave request: $e',
      );
    }
  }

  /// Delete an existing leave request
  Future<AttendanceActionResult> deleteLeaveRequest({
    required String requestId,
    required String employeeId,
    required String date,
  }) async {
    try {
      await _firestore.collection('leave_requests').doc(requestId).delete();
      return AttendanceActionResult.ok(
        message: 'Leave request deleted successfully!',
      );
    } catch (e) {
      debugPrint('Error deleting leave request: $e');
      return AttendanceActionResult.fail(
        message: 'Failed to delete leave request: $e',
      );
    }
  }

  /// Watch employee's leave requests stream
  Stream<List<LeaveRequest>> watchLeaveRequests(String employeeId) {
    final cleanEmpId = employeeId.trim();
    return _firestore
        .collection('leave_requests')
        .where('employeeId', isEqualTo: cleanEmpId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => LeaveRequest.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
      return list;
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
