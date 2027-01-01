import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../config/face_recognition_config.dart';
import '../utils/attendance_rules.dart';
import 'face_recognition_service.dart';
import 'location_service.dart';
import 'notification_service.dart';

/// Represents a discrete break interval during the work day.
class BreakRecord {
  final DateTime startTime;
  final DateTime? endTime;

  const BreakRecord({required this.startTime, this.endTime});

  bool get isOngoing => endTime == null;

  /// Duration of this break clamped safely to [cutoff] so an unfinished break
  /// never carries into the next day or produces a negative duration.
  Duration durationUpTo(DateTime cutoff) {
    final end = endTime ?? cutoff;
    final diff = end.difference(startTime);
    return diff.isNegative ? Duration.zero : diff;
  }

  Duration get duration => durationUpTo(DateTime.now());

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
  final bool isAutoCheckout;
  final String? checkoutType;
  final String? checkoutSource;
  final String? autoCheckoutReason;
  final bool payrollRequiresReview;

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
    this.officeStartTime = AttendanceRules.officeStartTimeFormatted,
    this.officeEndTime = AttendanceRules.officeEndTimeFormatted,
    this.lastBreakStart,
    this.lastBreakEnd,
    this.leaveType,
    this.leaveReason,
    this.leaveStatus,
    this.isAutoCheckout = false,
    this.checkoutType,
    this.checkoutSource,
    this.autoCheckoutReason,
    this.payrollRequiresReview = false,
  });

  bool get isCheckedIn => checkInTime != null;

  /// True when the record was finalized automatically at 10:00 PM IST.
  bool get isForgotCheckout => AttendanceRules.isAutoCheckoutRecord(
        isAutoCheckout: isAutoCheckout,
        checkoutType: checkoutType,
        checkoutSource: checkoutSource,
        status: status,
      );

  /// True when checked out manually or finalized automatically.
  bool get isCompleted => checkOutTime != null || isForgotCheckout;

  /// True when checked out manually (verified working duration).
  bool get isVerifiedCheckout => checkOutTime != null && !isForgotCheckout;

  bool get isWorking => isCheckedIn && !isCompleted;

  bool get isLeave =>
      status.toLowerCase() == 'leave' && leaveStatus?.toLowerCase() != 'rejected';

  /// Selects and deduplicates valid break sessions from `breaks` (preferred
  /// when non-empty) or legacy `breakSessions`, ignoring null/invalid entries.
  static List<BreakRecord> selectUniqueBreaks(
    dynamic breaksField,
    dynamic breakSessionsField,
  ) {
    final dynamic rawBreaks =
        (breaksField is List && breaksField.isNotEmpty)
            ? breaksField
            : (breakSessionsField is List ? breakSessionsField : const []);

    final List<BreakRecord> parsed = [];
    final Set<String> seenKeys = {};

    DateTime? parseTs(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) {
        final trimmed = val.trim();
        if (trimmed.isEmpty ||
            trimmed == '--' ||
            trimmed == '-- : --' ||
            trimmed.toLowerCase() == 'null') {
          return null;
        }
        return DateTime.tryParse(trimmed);
      }
      return null;
    }

    for (final item in rawBreaks) {
      if (item is! Map) continue;
      final map = item is Map<String, dynamic>
          ? item
          : Map<String, dynamic>.from(item);
      final start = parseTs(map['startTime']);
      if (start == null) continue;
      final end = parseTs(map['endTime']);
      if (end != null && end.isBefore(start)) continue;

      final key =
          '${start.toUtc().millisecondsSinceEpoch}_${end?.toUtc().millisecondsSinceEpoch ?? 'open'}';
      if (!seenKeys.add(key)) continue;

      parsed.add(BreakRecord(startTime: start, endTime: end));
    }

    return parsed;
  }

  /// Total sum of all valid break durations for this attendance day.
  /// Ongoing breaks never carry past [checkOutTime] or past a previous day's
  /// 10:00 PM IST cutoff.
  Duration get totalBreakDuration {
    final now = DateTime.now();
    final DateTime cutoff = checkOutTime ??
        (AttendanceRules.getAutoCheckoutUtcInstant(date) != null &&
                now.isAfter(AttendanceRules.getAutoCheckoutUtcInstant(date)!)
            ? AttendanceRules.getAutoCheckoutUtcInstant(date)!
            : now);
    int totalMs = 0;
    for (final b in breaks) {
      totalMs += b.durationUpTo(cutoff).inMilliseconds;
    }
    return Duration(milliseconds: totalMs);
  }

  /// Net working duration after applying the `45m paid break + 15m grace`
  /// deduction policy.
  /// For legacy auto-checkout records lacking a checkout timestamp, falls back
  /// to the fixed 10:00 PM IST cutoff for [date] instead of `DateTime.now()`.
  Duration get effectiveWorkingDuration {
    if (checkInTime == null) return Duration.zero;
    final effectiveOut = checkOutTime ??
        (isForgotCheckout
            ? AttendanceRules.getAutoCheckoutUtcInstant(date)
            : null);
    return AttendanceRules.calculateWorkingDuration(
      checkInTime: checkInTime!,
      checkOutTime: effectiveOut,
      totalBreakDuration: totalBreakDuration,
    );
  }

  BreakRecord? get currentActiveBreak =>
      breaks.where((b) => b.isOngoing).firstOrNull;

  /// Actual recorded break minutes for this day.
  int get actualBreakMinutes => totalBreakDuration.inMinutes;

  /// Daily break deduction actually subtracted from working hours under the
  /// `45m paid break + 15m grace` policy.
  int get deductibleBreakMinutes =>
      AttendanceRules.calculateDeductibleBreakMinutes(actualBreakMinutes);

  /// Daily break deduction duration under the `45m paid break + 15m grace` policy.
  Duration get deductibleBreakDuration =>
      AttendanceRules.calculateDeductibleBreak(totalBreakDuration);

  /// Extra break penalty minutes — always 0 under the fixed 45-minute policy.
  int get extraBreakMinutes => 0;

  /// Extra break penalty duration — always zero under the fixed 45-minute policy.
  Duration get extraBreakDuration => Duration.zero;

  /// Overtime duration worked after 07:00 PM.
  /// Always [Duration.zero] for automatic (Forgot Checkout) records.
  Duration get overtimeDuration {
    if (isForgotCheckout) return Duration.zero;
    if (checkOutTime != null) {
      return AttendanceRules.calculateOvertime(checkOutTime!);
    }
    if (checkInTime != null) {
      return AttendanceRules.calculateOngoingOvertime();
    }
    return Duration(minutes: extraTimeMinutes);
  }

  /// Formatted overtime string, e.g. "+00h 15m" or "+01h 00m"
  String get formattedOvertime =>
      AttendanceRules.formatOvertime(overtimeDuration);

  /// Whether attendance satisfies full day requirements
  bool get isFullDay =>
      !isForgotCheckout &&
      (status.toUpperCase() == AttendanceRules.statusFullDay ||
          status.toLowerCase() == 'present');

  /// Whether attendance resulted in half day
  bool get isHalfDay =>
      !isForgotCheckout &&
      status.toUpperCase() == AttendanceRules.statusHalfDay;

  /// Formatted working hours vs standard shift slash display: "07h 30m / 08h 30m"
  String get slashWorkingTimeDisplay {
    final workStr = AttendanceRules.formatDurationHoursMinutes(
      effectiveWorkingDuration,
    );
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

    final List<BreakRecord> parsedBreaks = AttendanceRecord.selectUniqueBreaks(
      data['breaks'],
      data['breakSessions'],
    );

    final bool isOnBreak =
        data['isOnBreak'] == true || parsedBreaks.any((b) => b.isOngoing);

    final int computedBreakMinutes = parsedBreaks.fold<int>(
      0,
      (total, b) => total + b.duration.inMinutes,
    );

    final int breakMins =
        (data['breakMinutes'] as num?)?.toInt() ??
        (data['totalBreakMinutes'] as num?)?.toInt() ??
        computedBreakMinutes;

    final int totalBreakMins =
        (data['totalBreakMinutes'] as num?)?.toInt() ??
        (data['breakMinutes'] as num?)?.toInt() ??
        computedBreakMinutes;

    final DateTime? checkIn =
        parseTimestamp(data['checkInTime']) ?? parseTimestamp(data['checkIn']);
    final DateTime? checkOut =
        parseTimestamp(data['checkOutTime']) ??
        parseTimestamp(data['checkOut']);

    final double? inLat =
        (data['checkInLatitude'] as num?)?.toDouble() ??
        (data['latitude'] as num?)?.toDouble();
    final double? inLon =
        (data['checkInLongitude'] as num?)?.toDouble() ??
        (data['longitude'] as num?)?.toDouble();
    final double? outLat = (data['checkOutLatitude'] as num?)?.toDouble();
    final double? outLon = (data['checkOutLongitude'] as num?)?.toDouble();

    final String rawStatus = data['status']?.toString() ?? 'Working';
    final bool isAutoFlag = data['isAutoCheckout'] == true;
    final String? checkoutTypeVal = data['checkoutType']?.toString();
    final String? checkoutSourceVal = data['checkoutSource']?.toString();
    final String? autoCheckoutReasonVal = data['autoCheckoutReason']?.toString();
    final bool isAuto = AttendanceRules.isAutoCheckoutRecord(
      isAutoCheckout: isAutoFlag,
      checkoutType: checkoutTypeVal,
      checkoutSource: checkoutSourceVal,
      status: rawStatus,
    );

    // Extra / Overtime calculation fallback — strictly zero for auto-checkout.
    final int overtimeMins = isAuto
        ? 0
        : ((data['extraTimeMinutes'] as num?)?.toInt() ??
            (data['overtimeMinutes'] as num?)?.toInt() ??
            (checkOut != null
                ? AttendanceRules.calculateOvertime(checkOut).inMinutes
                : 0));

    final String overtimeStr = isAuto
        ? '+00h 00m'
        : (data['extraTime']?.toString() ??
            data['overtime']?.toString() ??
            AttendanceRules.formatOvertime(Duration(minutes: overtimeMins)));

    final String resolvedStatus;
    if (isAuto) {
      resolvedStatus = AttendanceRules.statusForgotCheckout;
    } else if (rawStatus.toLowerCase() == 'leave') {
      resolvedStatus = AttendanceRules.statusLeave;
    } else if (checkOut != null && checkIn != null) {
      resolvedStatus = AttendanceRules.calculateFinalStatus(
        checkInTime: checkIn,
        checkOutTime: checkOut,
      );
    } else {
      resolvedStatus = AttendanceRules.normalizeStatus(rawStatus);
    }

    final bool requiresReview =
        isAuto || data['payrollRequiresReview'] == true;

    final String empIdVal =
        data['employeeId']?.toString() ?? data['empId']?.toString() ?? '';

    return AttendanceRecord(
      id: doc.id,
      uid: data['uid']?.toString(),
      employeeId: empIdVal,
      date: data['date']?.toString() ?? '',
      checkInTime: checkIn,
      checkOutTime: checkOut,
      workingHours:
          data['workingHours']?.toString() ??
          data['workingMinutes']?.toString() ??
          '0h 0m',
      status: resolvedStatus,
      checkInLatitude: inLat,
      checkInLongitude: inLon,
      checkOutLatitude: outLat,
      checkOutLongitude: outLon,
      breaks: parsedBreaks,
      isOnBreak: isOnBreak,
      breakMinutes: breakMins,
      totalBreakMinutes: totalBreakMins,
      standardWorkingMinutes:
          (data['standardWorkingMinutes'] as num?)?.toInt() ??
          AttendanceRules.standardWorkingMinutes,
      extraTimeMinutes: overtimeMins,
      extraTime: overtimeStr,
      officeStartTime: data['officeStartTime']?.toString() ??
          AttendanceRules.officeStartTimeFormatted,
      officeEndTime: data['officeEndTime']?.toString() ??
          AttendanceRules.officeEndTimeFormatted,
      lastBreakStart: parseTimestamp(data['lastBreakStart']),
      lastBreakEnd: parseTimestamp(data['lastBreakEnd']),
      leaveType: data['leaveType']?.toString(),
      leaveReason: data['leaveReason']?.toString(),
      leaveStatus: data['leaveStatus']?.toString(),
      isAutoCheckout: isAuto,
      checkoutType: checkoutTypeVal,
      checkoutSource: checkoutSourceVal ??
          (isAuto
              ? AttendanceRules.checkoutSourceAuto
              : (checkOut != null ? AttendanceRules.checkoutSourceManual : null)),
      autoCheckoutReason: autoCheckoutReasonVal,
      payrollRequiresReview: requiresReview,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (uid != null) 'uid': uid,
      'employeeId': employeeId,
      'empId': employeeId,
      'date': date,
      'checkIn': checkInTime != null ? Timestamp.fromDate(checkInTime!) : null,
      'checkInTime': checkInTime != null
          ? Timestamp.fromDate(checkInTime!)
          : null,
      'checkOut': checkOutTime != null
          ? Timestamp.fromDate(checkOutTime!)
          : null,
      'checkOutTime': checkOutTime != null
          ? Timestamp.fromDate(checkOutTime!)
          : null,
      'workingHours': workingHours,
      'workingMinutes': workingHours,
      'status': status,
      'latitude': checkInLatitude,
      'longitude': checkInLongitude,
      'checkInLatitude': checkInLatitude,
      'checkInLongitude': checkInLongitude,
      'checkOutLatitude': checkOutLatitude,
      'checkOutLongitude': checkOutLongitude,
      'locationVerified': checkInLatitude != null && checkInLongitude != null,
      'breaks': breaks.map((b) => b.toMap()).toList(),
      'breakSessions': breaks.map((b) => b.toMap()).toList(),
      'isOnBreak': isOnBreak,
      'breakMinutes': breakMinutes,
      'totalBreakMinutes': totalBreakMinutes,
      'standardWorkingMinutes': standardWorkingMinutes,
      'extraTimeMinutes': extraTimeMinutes,
      'overtimeMinutes': extraTimeMinutes,
      'extraTime': extraTime,
      'officeStartTime': officeStartTime,
      'officeEndTime': officeEndTime,
      'lastBreakStart': lastBreakStart != null
          ? Timestamp.fromDate(lastBreakStart!)
          : null,
      'lastBreakEnd': lastBreakEnd != null
          ? Timestamp.fromDate(lastBreakEnd!)
          : null,
      'leaveType': leaveType,
      'leaveReason': leaveReason,
      'leaveStatus': leaveStatus,
      'isAutoCheckout': isAutoCheckout,
      if (checkoutType != null) 'checkoutType': checkoutType,
      if (checkoutSource != null) 'checkoutSource': checkoutSource,
      if (autoCheckoutReason != null) 'autoCheckoutReason': autoCheckoutReason,
      'payrollRequiresReview': payrollRequiresReview,
    };
  }
}

/// Represents an employee leave request linked to a date
class LeaveRequest {
  final String id;
  final String? userId;
  final String employeeId;
  final String? employeeName;
  final String? designation;
  final String date; // YYYY-MM-DD (primary or first date)
  final List<String> selectedDates; // All selected dates in YYYY-MM-DD
  final int totalDays;
  final String leaveType; // 'Casual Leave', 'Sick Leave', 'Emergency Leave', 'Half Day Leave', etc.
  final String reason;
  final String status; // 'Pending', 'Approved', 'Rejected'
  final String? rejectionReason;
  final String? adminComment;
  final String? adminRemarks;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime appliedAt;
  final DateTime? updatedAt;

  const LeaveRequest({
    required this.id,
    this.userId,
    required this.employeeId,
    this.employeeName,
    this.designation,
    required this.date,
    this.selectedDates = const [],
    this.totalDays = 1,
    required this.leaveType,
    required this.reason,
    required this.status,
    this.rejectionReason,
    this.adminComment,
    this.adminRemarks,
    this.reviewedBy,
    this.reviewedAt,
    required this.appliedAt,
    this.updatedAt,
  });

  /// All dates covered by this leave request
  List<String> get dates =>
      selectedDates.isNotEmpty ? selectedDates : (date.isNotEmpty ? [date] : const []);

  /// Alias for dates
  List<String> get effectiveDates => dates;

  /// Whether the leave request has been approved
  bool get isApproved => status.toLowerCase() == 'approved';

  /// Whether the leave request has been rejected
  bool get isRejected => status.toLowerCase() == 'rejected';

  /// Whether the leave request is pending review
  bool get isPending => status.toLowerCase() == 'pending';

  /// Whether this request has reached a final admin decision
  bool get isFinalized => !isPending;

  /// Effective admin response message or remarks
  String? get adminResponse {
    if (adminRemarks != null && adminRemarks!.trim().isNotEmpty) {
      return adminRemarks!.trim();
    }
    if (adminComment != null && adminComment!.trim().isNotEmpty) {
      return adminComment!.trim();
    }
    if (rejectionReason != null && rejectionReason!.trim().isNotEmpty) {
      return rejectionReason!.trim();
    }
    return null;
  }

  factory LeaveRequest.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};

    DateTime parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val) ?? DateTime.now();
      return DateTime.now();
    }

    final rawDates = data['selectedDates'] ?? data['dates'];
    List<String> selectedDates = [];
    if (rawDates is List) {
      selectedDates = rawDates.map((e) => e.toString()).toList();
    } else if (data['date'] != null && data['date'].toString().isNotEmpty) {
      selectedDates = [data['date'].toString()];
    }

    final totalDays = data['totalDays'] is int
        ? data['totalDays'] as int
        : (int.tryParse(data['totalDays']?.toString() ?? '') ??
            (selectedDates.isNotEmpty ? selectedDates.length : 1));

    final primaryDate = data['date']?.toString() ??
        (selectedDates.isNotEmpty ? selectedDates.first : '');

    final rawStatus = (data['status'] ?? 'Pending').toString().trim();
    String normalizedStatus = 'Pending';
    if (rawStatus.toLowerCase() == 'approved') {
      normalizedStatus = 'Approved';
    } else if (rawStatus.toLowerCase() == 'rejected') {
      normalizedStatus = 'Rejected';
    } else {
      normalizedStatus = 'Pending';
    }

    final adminRemarksVal = data['adminRemarks']?.toString() ??
        data['adminComment']?.toString() ??
        data['adminNote']?.toString() ??
        data['rejectionReason']?.toString();

    final reviewedByVal = data['reviewedBy']?.toString() ??
        data['actionBy']?.toString() ??
        data['approvedBy']?.toString();

    final reviewedAtVal = data['reviewedAt'] != null
        ? parseTimestamp(data['reviewedAt'])
        : (data['approvedAt'] != null
            ? parseTimestamp(data['approvedAt'])
            : (data['rejectedAt'] != null
                ? parseTimestamp(data['rejectedAt'])
                : (data['updatedAt'] != null && normalizedStatus != 'Pending'
                    ? parseTimestamp(data['updatedAt'])
                    : null)));

    return LeaveRequest(
      id: doc.id,
      userId: data['userId']?.toString() ?? data['uid']?.toString(),
      employeeId: data['employeeId']?.toString() ?? data['empId']?.toString() ?? '',
      employeeName: data['employeeName']?.toString() ??
          data['Username']?.toString() ??
          data['name']?.toString(),
      designation: data['designation']?.toString() ??
          data['position']?.toString() ??
          data['role']?.toString(),
      date: primaryDate,
      selectedDates: selectedDates,
      totalDays: totalDays,
      leaveType: data['leaveType']?.toString() ?? 'Casual Leave',
      reason: data['reason']?.toString() ?? (data['message']?.toString() ?? ''),
      status: normalizedStatus,
      rejectionReason: data['rejectionReason']?.toString() ?? adminRemarksVal,
      adminComment: data['adminComment']?.toString() ?? adminRemarksVal,
      adminRemarks: adminRemarksVal,
      reviewedBy: reviewedByVal,
      reviewedAt: reviewedAtVal,
      appliedAt: parseTimestamp(data['appliedAt'] ?? data['createdAt']),
      updatedAt: data['updatedAt'] != null
          ? parseTimestamp(data['updatedAt'])
          : null,
    );
  }

  LeaveRequest copyWith({
    String? id,
    String? userId,
    String? employeeId,
    String? employeeName,
    String? designation,
    String? date,
    List<String>? selectedDates,
    int? totalDays,
    String? leaveType,
    String? reason,
    String? status,
    String? rejectionReason,
    String? adminComment,
    String? adminRemarks,
    String? reviewedBy,
    DateTime? reviewedAt,
    DateTime? appliedAt,
    DateTime? updatedAt,
  }) {
    return LeaveRequest(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      designation: designation ?? this.designation,
      date: date ?? this.date,
      selectedDates: selectedDates ?? this.selectedDates,
      totalDays: totalDays ?? this.totalDays,
      leaveType: leaveType ?? this.leaveType,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      adminComment: adminComment ?? this.adminComment,
      adminRemarks: adminRemarks ?? this.adminRemarks,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      appliedAt: appliedAt ?? this.appliedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    final effectiveDates = selectedDates.isNotEmpty ? selectedDates : [date];
    return {
      if (userId != null) 'userId': userId,
      if (userId != null) 'uid': userId,
      'employeeId': employeeId,
      'empId': employeeId,
      if (employeeName != null) 'employeeName': employeeName,
      if (employeeName != null) 'name': employeeName,
      if (employeeName != null) 'Username': employeeName,
      if (designation != null) 'designation': designation,
      if (designation != null) 'position': designation,
      'date': date,
      'selectedDates': effectiveDates,
      'dates': effectiveDates,
      'totalDays': totalDays > 0 ? totalDays : effectiveDates.length,
      'leaveType': leaveType,
      'reason': reason,
      'message': reason,
      'status': status,
      if (rejectionReason != null) 'rejectionReason': rejectionReason,
      if (adminComment != null) 'adminComment': adminComment,
      if (adminRemarks != null) 'adminRemarks': adminRemarks,
      if (reviewedBy != null) 'reviewedBy': reviewedBy,
      if (reviewedAt != null) 'reviewedAt': Timestamp.fromDate(reviewedAt!),
      'appliedAt': Timestamp.fromDate(appliedAt),
      'createdAt': Timestamp.fromDate(appliedAt),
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
  final dynamic data;

  const AttendanceActionResult({
    required this.success,
    required this.message,
    this.record,
    this.matchPercentage,
    this.distanceMeters,
    this.data,
  });

  factory AttendanceActionResult.ok({
    required String message,
    AttendanceRecord? record,
    double? matchPercentage,
    double? distanceMeters,
    dynamic data,
  }) => AttendanceActionResult(
    success: true,
    message: message,
    record: record,
    matchPercentage: matchPercentage,
    distanceMeters: distanceMeters,
    data: data,
  );

  factory AttendanceActionResult.fail({
    required String message,
    AttendanceRecord? record,
    double? matchPercentage,
    double? distanceMeters,
    dynamic data,
  }) => AttendanceActionResult(
    success: false,
    message: message,
    record: record,
    matchPercentage: matchPercentage,
    distanceMeters: distanceMeters,
    data: data,
  );
}

/// Service implementing Firestore attendance & face verification workflows
class AttendanceService {
  AttendanceService._();

  static final AttendanceService instance = AttendanceService._();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  // Working duration requirement: 8 hours for full-day Present
  static const int fullDayRequiredHours = 8;

  // ===========================================================================
  // AUTHORITATIVE BACKEND CALLABLE CONTRACTS (dot_shot_admin/functions/index.js)
  // NOTE: Do NOT switch live client calls to these callables until the
  // Cloud Functions are deployed and verified on the target Firebase project
  // (requires `cloud_functions` package addition and user approval).
  // ===========================================================================

  /// Feature flag reserved for post-deployment cutover to callable Functions.
  static const bool useServerAttendanceCallables = false;

  /// Callable: `{ name?: string }` -> `{ employeeId: string, assigned: bool }`
  static const String assignEmployeeIdCallable = 'assignEmployeeId';

  /// Callable: `{ latitude: number, longitude: number, isMocked?: bool }`
  /// -> `{ success: bool, attendanceId: string, date: string, distanceMeters: number }`
  /// Note: `isMocked` is treated by the backend strictly as an advisory signal.
  static const String employeeCheckInCallable = 'employeeCheckIn';

  /// Callable: `{ latitude: number, longitude: number, isMocked?: bool }`
  /// -> `{ success: bool, attendanceId: string, status: string, workingHours: string, overtimeMinutes: number, extraTime: string }`
  static const String employeeCheckOutCallable = 'employeeCheckOut';

  /// Callable (Admin/Manager only): `{ requestId: string, decision: 'Approved' | 'Rejected', remarks?: string }`
  static const String reviewLeaveRequestCallable = 'reviewLeaveRequest';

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

  /// Get current employee ID, strictly resolved from users/{uid}
  Future<String> resolveCurrentEmployeeId() async {
    if (Firebase.apps.isEmpty) return 'EMP001';
    final user = _auth.currentUser;
    if (user == null) return 'EMP001';

    try {
      // 1. Check user document in 'users' by primary auth UID
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data();
        final empId = data?['employeeId'] ?? data?['empId'];
        if (empId != null && empId.toString().trim().isNotEmpty) {
          return empId.toString().trim();
        }
      }

      // 2. Query users where uid == user.uid (fallback)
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

    // Default canonical employee ID derived from UID, persisted permanently to users/{uid}
    final suffix = user.uid.length >= 6
        ? user.uid.substring(user.uid.length - 6).toUpperCase()
        : user.uid.toUpperCase();
    final canonicalId = 'EMP-$suffix';

    try {
      await _firestore.collection('users').doc(user.uid).set({
        'employeeId': canonicalId,
        'empId': canonicalId,
        'uid': user.uid,
        'email': user.email ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error persisting canonical employee ID: $e');
    }

    return canonicalId;
  }

  /// Get current employee display name, resolved from FirebaseAuth or users/{uid}
  Future<String> resolveCurrentEmployeeName() async {
    final user = _auth.currentUser;
    if (user == null) return 'Employee';

    if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
      return user.displayName!.trim();
    }

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data();
        final name = data?['Username'] ??
            data?['name'] ??
            data?['displayName'] ??
            data?['fullName'];
        if (name != null && name.toString().trim().isNotEmpty) {
          return name.toString().trim();
        }
      }

      final query = await _firestore
          .collection('users')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        final name = data['Username'] ??
            data['name'] ??
            data['displayName'] ??
            data['fullName'];
        if (name != null && name.toString().trim().isNotEmpty) {
          return name.toString().trim();
        }
      }
    } catch (e) {
      debugPrint('Error resolving employee name: $e');
    }

    if (user.email != null && user.email!.isNotEmpty) {
      final prefix = user.email!.split('@').first;
      if (prefix.isNotEmpty) return prefix;
    }

    return 'Employee';
  }

  /// Get current employee designation/position, resolved from users/{uid}
  Future<String> resolveCurrentEmployeeDesignation() async {
    final user = _auth.currentUser;
    if (user == null) return 'Team Member';

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data();
        final desig = data?['designation'] ??
            data?['position'] ??
            data?['role'] ??
            data?['jobTitle'] ??
            data?['title'];
        if (desig != null && desig.toString().trim().isNotEmpty) {
          return desig.toString().trim();
        }
      }

      final query = await _firestore
          .collection('users')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        final desig = data['designation'] ??
            data['position'] ??
            data['role'] ??
            data['jobTitle'] ??
            data['title'];
        if (desig != null && desig.toString().trim().isNotEmpty) {
          return desig.toString().trim();
        }
      }
    } catch (e) {
      debugPrint('Error resolving employee designation: $e');
    }

    return 'Team Member';
  }

  /// Register or update user face embedding in Firestore, securely locked to currentUser.uid.
  /// Biometric data is saved ONLY inside users/{currentUser.uid}.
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
    final String cleanEmpId = employeeId.trim().isNotEmpty
        ? employeeId.trim()
        : await resolveCurrentEmployeeId();

    // Validate face embedding
    if (!FaceRecognitionService.isValidEmbedding(faceEmbedding)) {
      throw Exception(
        'Invalid face biometric embedding. A valid numeric vector is required.',
      );
    }

    // Save directly and ONLY under users/{currentUid} as the primary canonical source of truth
    await _firestore.collection('users').doc(currentUid).set({
      'uid': currentUid,
      'email': user.email ?? '',
      'EmailAddress': user.email ?? '',
      'Username': name.trim(),
      'name': name.trim(),
      'employeeId': cleanEmpId,
      'empId': cleanEmpId,
      'faceRegistered': true,
      'hasRegisteredFace': true,
      'faceEmbedding': faceEmbedding,
      'faceModelVersion': FaceRecognitionConfig.currentModelVersion,
      'faceRegisteredAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Get registered face embedding strictly bound to the currently logged-in user account.
  /// Rejects legacy landmark embeddings unless allowLegacy is explicitly true.
  Future<List<double>?> getRegisteredFaceEmbedding([
    String? employeeId,
    bool allowLegacy = false,
  ]) async {
    if (Firebase.apps.isEmpty) return null;
    final currentUid = _auth.currentUser?.uid;
    if (currentUid == null) return null;

    try {
      // Primary canonical source of truth: currently authenticated user doc users/{currentUid}
      final uidDoc = await _firestore.collection('users').doc(currentUid).get();
      if (uidDoc.exists) {
        final data = uidDoc.data();
        final version = data?['faceModelVersion'] as String?;

        // Guard against cross-space comparison between legacy landmark and MobileFaceNet embeddings
        if (!allowLegacy &&
            version != FaceRecognitionConfig.currentModelVersion) {
          debugPrint(
            '[AttendanceService] User has legacy or unverified face model version ($version). Re-registration required.',
          );
          return null;
        }

        final raw = data?['faceEmbedding'];
        final parsed = FaceRecognitionService.parseEmbedding(raw);
        if (FaceRecognitionService.isValidEmbedding(parsed)) {
          return parsed;
        }
      }
    } catch (e) {
      debugPrint('Error getting registered embedding: $e');
    }

    return null;
  }

  /// Get the model version of the registered face embedding for the current user.
  Future<String?> getRegisteredFaceModelVersion([String? employeeId]) async {
    if (Firebase.apps.isEmpty) return null;
    final currentUid = _auth.currentUser?.uid;
    if (currentUid == null) return null;

    try {
      final uidDoc = await _firestore.collection('users').doc(currentUid).get();
      if (uidDoc.exists) {
        return uidDoc.data()?['faceModelVersion'] as String?;
      }
    } catch (e) {
      debugPrint('Error getting face model version: $e');
    }

    return null;
  }

  /// Stream of today's attendance record for the authenticated employee.
  /// Uses primary UID + Date query so it is immune to employeeId formatting changes or race conditions.
  Stream<AttendanceRecord?> watchTodayAttendance([String? employeeId]) {
    if (Firebase.apps.isEmpty) return const Stream.empty();
    final user = _auth.currentUser;
    final today = formatDateKey(DateTime.now());

    if (user != null) {
      return _firestore
          .collection('attendance')
          .where('uid', isEqualTo: user.uid)
          .where('date', isEqualTo: today)
          .limit(1)
          .snapshots()
          .map((snapshot) {
            if (snapshot.docs.isNotEmpty) {
              return AttendanceRecord.fromFirestore(snapshot.docs.first);
            }
            return null;
          });
    }

    final empId = employeeId ?? 'EMP001';
    final attendanceId = getAttendanceId(empId, today);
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
  Future<AttendanceRecord?> getTodayAttendance([String? employeeId]) async {
    final user = _auth.currentUser;
    final today = formatDateKey(DateTime.now());

    try {
      if (user != null) {
        final query = await _firestore
            .collection('attendance')
            .where('uid', isEqualTo: user.uid)
            .where('date', isEqualTo: today)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          return AttendanceRecord.fromFirestore(query.docs.first);
        }
      }

      final empId = employeeId ?? await resolveCurrentEmployeeId();
      final attendanceId = getAttendanceId(empId, today);
      final doc = await _firestore
          .collection('attendance')
          .doc(attendanceId)
          .get();
      if (!doc.exists) return null;
      return AttendanceRecord.fromFirestore(doc);
    } catch (e) {
      debugPrint('Error getting today attendance: $e');
      return null;
    }
  }

  // ===========================================================================
  // CHECK-IN FLOW (Decision Logic):
  // 1. Authenticate UID from FirebaseAuth.currentUser
  // 2. Resolve canonical employeeId from users/{uid}
  // 3. Load registered face from users/{uid}
  // 4. Compare scanned embedding against registered face (>= 65%)
  // 5. GPS verification -> distance <= 50m
  // 6. Already checked in check -> Reject duplicate check-in
  // 7. Save Check-In record to Firestore
  // 8. Return structured AttendanceActionResult
  // ===========================================================================
  Future<AttendanceActionResult> performCheckIn({
    required String employeeId,
    required List<double> scannedEmbedding,
    LocationCheckResult? precheckedLocation,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      return AttendanceActionResult.fail(
        message: 'No authenticated user found. Please log in.',
      );
    }

    // 1. Resolve canonical employee ID from users/{uid}
    final String cleanEmpId = await resolveCurrentEmployeeId();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    // 2. Fetch registered face embedding strictly bound to current user UID
    final registeredEmbedding = await getRegisteredFaceEmbedding(cleanEmpId);
    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      final version = await getRegisteredFaceModelVersion(cleanEmpId);
      if (version != FaceRecognitionConfig.currentModelVersion) {
        return AttendanceActionResult.fail(
          message:
              'Face biometric requires update: Your face was registered with an older format. Please re-register your face to check in.',
        );
      }
      return AttendanceActionResult.fail(
        message:
            'Face is not registered for this account. Please register your face first.',
      );
    }

    // 3. Compare face embeddings (Threshold >= 65%)
    final match = FaceRecognitionService.compareEmbeddings(
      scannedEmbedding,
      registeredEmbedding,
    );

    if (!match.isMatch) {
      return AttendanceActionResult.fail(
        message:
            'Face verification failed. Face does not match the registered account.',
        matchPercentage: match.matchPercentage,
      );
    }

    // 4. GPS Verification: distance <= 50m (rejects mocked GPS when checked here).
    // NOTE: Client-side checks can be bypassed on rooted/modified devices;
    // authoritative geofencing should run on a trusted backend.
    final LocationCheckResult locationResult =
        precheckedLocation ??
        await LocationService.instance.checkOfficeProximity();

    if (locationResult.isMocked || !locationResult.isWithinOffice) {
      return AttendanceActionResult.fail(
        message:
            locationResult.errorMessage ??
            'You are outside the allowed office location (maximum 50m).',
        distanceMeters: locationResult.distanceMeters,
        matchPercentage: match.matchPercentage,
      );
    }

    // 5. Check if already checked in today (lookup by document ID and fallback query by uid+date)
    DocumentSnapshot? existingDoc;
    final directDoc = await _firestore
        .collection('attendance')
        .doc(attendanceId)
        .get();
    if (directDoc.exists) {
      existingDoc = directDoc;
    } else {
      final query = await _firestore
          .collection('attendance')
          .where('uid', isEqualTo: user.uid)
          .where('date', isEqualTo: today)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        existingDoc = query.docs.first;
      }
    }

    if (existingDoc != null && existingDoc.exists) {
      final record = AttendanceRecord.fromFirestore(existingDoc);
      if (record.isCheckedIn) {
        return AttendanceActionResult.fail(
          message:
              'Already checked in for today at ${_formatTimeOnly(record.checkInTime!)}.',
          record: record,
        );
      }
    }

    // 6. Save Check-In to Firestore with current user UID
    final checkInTimestamp = FieldValue.serverTimestamp();
    final DateTime checkInNow = DateTime.now();
    final String targetDocId = existingDoc?.id ?? attendanceId;

    final data = {
      'uid': user.uid,
      'employeeId': cleanEmpId,
      'empId': cleanEmpId,
      'date': today,
      'checkIn': checkInTimestamp,
      'checkInTime': checkInTimestamp,
      'checkOut': null,
      'checkOutTime': null,
      'workingHours': '0h 0m',
      'workingMinutes': '0h 0m',
      'status': AttendanceRules.statusWorking,
      'latitude': locationResult.latitude,
      'longitude': locationResult.longitude,
      'checkInLatitude': locationResult.latitude,
      'checkInLongitude': locationResult.longitude,
      'checkOutLatitude': null,
      'checkOutLongitude': null,
      'locationVerified': true,
      'breaks': [],
      'breakSessions': [],
      'isOnBreak': false,
      'officeStartTime': AttendanceRules.officeStartTimeFormatted,
      'officeEndTime': AttendanceRules.officeEndTimeFormatted,
      'standardWorkingMinutes': AttendanceRules.standardWorkingMinutes,
      'breakMinutes': 0,
      'totalBreakMinutes': 0,
      'extraTimeMinutes': 0,
      'overtimeMinutes': 0,
      'extraTime': '+00h 00m',
      'lastBreakStart': null,
      'lastBreakEnd': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    await _firestore
        .collection('attendance')
        .doc(targetDocId)
        .set(data, SetOptions(merge: true));

    final updatedRecord = AttendanceRecord(
      id: targetDocId,
      uid: user.uid,
      employeeId: cleanEmpId,
      date: today,
      checkInTime: checkInNow,
      checkOutTime: null,
      workingHours: '00h 00m',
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
      officeStartTime: AttendanceRules.officeStartTimeFormatted,
      officeEndTime: AttendanceRules.officeEndTimeFormatted,
    );

    return AttendanceActionResult.ok(
      message:
          'Check-In Successful! Face verified (${match.matchPercentage.toStringAsFixed(1)}%) within office perimeter.',
      record: updatedRecord,
      matchPercentage: match.matchPercentage,
      distanceMeters: locationResult.distanceMeters,
    );
  }

  // ===========================================================================
  // CHECK-OUT FLOW (Decision Logic):
  // 1. Authenticate UID from FirebaseAuth.currentUser
  // 2. Resolve canonical employeeId from users/{uid}
  // 3. Load registered face from users/{uid}
  // 4. Compare scanned embedding against registered face (>= 65%)
  // 5. GPS verification -> distance <= 50m
  // 6. Look up today's attendance record (attendanceId + query fallback)
  // 7. Validate record.uid == user.uid
  // 8. Validate checkInTime != null
  // 9. Validate checkOutTime == null (prevent duplicate checkout)
  // 10. Auto-close any active break session
  // 11. Calculate total break duration and net working hours
  // 12. Calculate final status (FULL DAY vs HALF DAY) via AttendanceRules
  // 13. Calculate overtime worked after 07:00 PM
  // 14. Update Firestore and return structured AttendanceActionResult
  // ===========================================================================
  Future<AttendanceActionResult> performCheckOut({
    required String employeeId,
    required List<double> scannedEmbedding,
    LocationCheckResult? precheckedLocation,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      return AttendanceActionResult.fail(
        message: 'No authenticated user found. Please log in.',
      );
    }

    // 1. Resolve canonical employee ID from users/{uid}
    final String cleanEmpId = await resolveCurrentEmployeeId();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    // 2. Verify face scan strictly bound to current user (Threshold >= 60%)
    final registeredEmbedding = await getRegisteredFaceEmbedding(cleanEmpId);
    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      final version = await getRegisteredFaceModelVersion(cleanEmpId);
      if (version != FaceRecognitionConfig.currentModelVersion) {
        return AttendanceActionResult.fail(
          message:
              'Face biometric requires update: Your face was registered with an older format. Please re-register your face to check out.',
        );
      }
      return AttendanceActionResult.fail(
        message:
            'Face is not registered for this account. Please register your face first.',
      );
    }

    final match = FaceRecognitionService.compareEmbeddings(
      scannedEmbedding,
      registeredEmbedding,
    );

    if (!match.isMatch) {
      return AttendanceActionResult.fail(
        message:
            'Face verification failed. Face does not match the registered account.',
        matchPercentage: match.matchPercentage,
      );
    }

    // 3. GPS verification: distance <= 50m (rejects mocked GPS when checked here).
    final LocationCheckResult locationResult =
        precheckedLocation ??
        await LocationService.instance.checkOfficeProximity();

    if (locationResult.isMocked || !locationResult.isWithinOffice) {
      return AttendanceActionResult.fail(
        message:
            locationResult.errorMessage ??
            'You are outside the allowed office location (maximum 50m).',
        distanceMeters: locationResult.distanceMeters,
        matchPercentage: match.matchPercentage,
      );
    }

    // 4. Fetch active attendance record to get checkInTime
    // Primary: look up by attendanceId (${employeeId}_${date})
    // Secondary: query by uid and date in case document ID differed
    DocumentSnapshot doc = await _firestore
        .collection('attendance')
        .doc(attendanceId)
        .get();
    String targetDocId = attendanceId;

    if (!doc.exists) {
      final query = await _firestore
          .collection('attendance')
          .where('uid', isEqualTo: user.uid)
          .where('date', isEqualTo: today)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        doc = query.docs.first;
        targetDocId = doc.id;
      } else {
        return AttendanceActionResult.fail(
          message:
              'Today\'s attendance record was not found. Check-In is required before Check-Out.',
        );
      }
    }

    final existingRecord = AttendanceRecord.fromFirestore(doc);

    // 5. Account and state validations
    if (existingRecord.uid != null && existingRecord.uid != user.uid) {
      return AttendanceActionResult.fail(
        message:
            'Your account is not authorized for this employee ID or attendance record.',
      );
    }

    if (existingRecord.checkInTime == null) {
      return AttendanceActionResult.fail(
        message: 'Check-In is required before Check-Out.',
      );
    }

    if (existingRecord.isForgotCheckout) {
      return AttendanceActionResult.fail(
        message:
            'This workday was finalized by automatic checkout (10:00 PM IST). Contact Admin for review.',
        record: existingRecord,
      );
    }

    if (existingRecord.checkOutTime != null) {
      return AttendanceActionResult.fail(
        message: 'Check-Out has already been completed.',
        record: existingRecord,
      );
    }

    // 6. Calculate total working hours reliably from timestamps deducting breaks
    final DateTime checkInTime = existingRecord.checkInTime!;
    final DateTime checkOutTime = DateTime.now();

    // Close any active break upon checkout
    final updatedBreaks = <BreakRecord>[];
    for (final b in existingRecord.breaks) {
      if (b.isOngoing) {
        updatedBreaks.add(
          BreakRecord(startTime: b.startTime, endTime: checkOutTime),
        );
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

    // Net actual productive working duration
    final Duration finalWorkDuration = AttendanceRules.calculateWorkingDuration(
      checkInTime: checkInTime,
      checkOutTime: checkOutTime,
      totalBreakDuration: totalBreakDuration,
    );
    final String workingHoursStr = AttendanceRules.formatDurationHoursMinutes(
      finalWorkDuration,
    );

    // Final status using centralized rules:
    // Check-In <= 10:45 AM AND Check-Out >= 07:00 PM -> FULL DAY
    // If either condition fails -> HALF DAY
    final String finalStatus = AttendanceRules.calculateFinalStatus(
      checkInTime: checkInTime,
      checkOutTime: checkOutTime,
    );

    // Overtime calculated strictly after 07:00 PM
    final Duration overtime = AttendanceRules.calculateOvertime(checkOutTime);
    final String overtimeStr = AttendanceRules.formatOvertime(overtime);

    // 7. Update Firestore record
    await _firestore.collection('attendance').doc(targetDocId).update({
      'uid': user.uid,
      'employeeId': cleanEmpId,
      'empId': cleanEmpId,
      'checkOut': FieldValue.serverTimestamp(),
      'checkOutTime': FieldValue.serverTimestamp(),
      'workingHours': workingHoursStr,
      'workingMinutes': workingHoursStr,
      'status': finalStatus,
      'isOnBreak': false,
      'breakMinutes': totalBreakMinutes,
      'totalBreakMinutes': totalBreakMinutes,
      'deductibleBreakMinutes':
          AttendanceRules.calculateDeductibleBreakMinutes(totalBreakMinutes),
      'extraTimeMinutes': overtime.inMinutes,
      'overtimeMinutes': overtime.inMinutes,
      'extraTime': overtimeStr,
      'officeStartTime': AttendanceRules.officeStartTimeFormatted,
      'officeEndTime': AttendanceRules.officeEndTimeFormatted,
      'standardWorkingMinutes': AttendanceRules.standardWorkingMinutes,
      'breaks': updatedBreaks.map((b) => b.toMap()).toList(),
      'breakSessions': updatedBreaks.map((b) => b.toMap()).toList(),
      'checkOutLatitude': locationResult.latitude,
      'checkOutLongitude': locationResult.longitude,
      'locationVerified': true,
      'isAutoCheckout': false,
      'checkoutType': AttendanceRules.checkoutTypeManual,
      'checkoutSource': AttendanceRules.checkoutSourceManual,
      'payrollRequiresReview': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final updatedRecord = AttendanceRecord(
      id: targetDocId,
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
      officeStartTime: AttendanceRules.officeStartTimeFormatted,
      officeEndTime: AttendanceRules.officeEndTimeFormatted,
      isAutoCheckout: false,
      checkoutType: AttendanceRules.checkoutTypeManual,
      checkoutSource: AttendanceRules.checkoutSourceManual,
      payrollRequiresReview: false,
    );

    final String overtimeSummary = overtime.inMinutes > 0
        ? ' • Overtime: $overtimeStr'
        : '';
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
    final user = _auth.currentUser;
    if (user == null) {
      return AttendanceActionResult.fail(
        message: 'No authenticated user found. Please log in.',
      );
    }

    final String cleanEmpId = await resolveCurrentEmployeeId();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    try {
      DocumentReference docRef = _firestore
          .collection('attendance')
          .doc(attendanceId);
      DocumentSnapshot doc = await docRef.get();
      if (!doc.exists) {
        final query = await _firestore
            .collection('attendance')
            .where('uid', isEqualTo: user.uid)
            .where('date', isEqualTo: today)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          doc = query.docs.first;
          docRef = doc.reference;
        } else {
          return AttendanceActionResult.fail(
            message: 'Cannot start break without checking in first.',
          );
        }
      }

      final record = AttendanceRecord.fromFirestore(doc);
      if (record.uid != null && record.uid != user.uid) {
        return AttendanceActionResult.fail(
          message:
              'Unauthorized: This attendance record belongs to another user.',
        );
      }

      if (record.isForgotCheckout || record.isCompleted) {
        return AttendanceActionResult.fail(
          message: record.isForgotCheckout
              ? 'Workday was finalized by automatic checkout (10:00 PM IST). Cannot take break.'
              : 'Workday is already completed. Cannot take break.',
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
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final updatedRecord = AttendanceRecord(
        id: docRef.id,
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
    final user = _auth.currentUser;
    if (user == null) {
      return AttendanceActionResult.fail(
        message: 'No authenticated user found. Please log in.',
      );
    }

    final String cleanEmpId = await resolveCurrentEmployeeId();
    final String today = formatDateKey(DateTime.now());
    final String attendanceId = getAttendanceId(cleanEmpId, today);

    try {
      DocumentReference docRef = _firestore
          .collection('attendance')
          .doc(attendanceId);
      DocumentSnapshot doc = await docRef.get();
      if (!doc.exists) {
        final query = await _firestore
            .collection('attendance')
            .where('uid', isEqualTo: user.uid)
            .where('date', isEqualTo: today)
            .limit(1)
            .get();
        if (query.docs.isNotEmpty) {
          doc = query.docs.first;
          docRef = doc.reference;
        } else {
          return AttendanceActionResult.fail(
            message: 'No active attendance record found.',
          );
        }
      }

      final record = AttendanceRecord.fromFirestore(doc);
      if (record.uid != null && record.uid != user.uid) {
        return AttendanceActionResult.fail(
          message:
              'Unauthorized: This attendance record belongs to another user.',
        );
      }

      if (record.isForgotCheckout || record.isCompleted) {
        return AttendanceActionResult.fail(
          message: record.isForgotCheckout
              ? 'Workday was finalized by automatic checkout (10:00 PM IST). Cannot resume break.'
              : 'Workday is already completed. Cannot resume break.',
        );
      }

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
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final updatedRecord = AttendanceRecord(
        id: docRef.id,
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
      return AttendanceActionResult.fail(
        message: 'Failed to resume from break: $e',
      );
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
  /// Stream date-wise attendance records for history
  Stream<List<AttendanceRecord>> watchAttendanceHistory([String? employeeId]) {
    if (Firebase.apps.isEmpty) return const Stream.empty();
    final user = _auth.currentUser;
    final cleanEmpId = employeeId?.trim() ?? '';

    Filter? queryFilter;
    if (user != null && cleanEmpId.isNotEmpty && cleanEmpId != user.uid) {
      queryFilter = Filter.or(
        Filter('uid', isEqualTo: user.uid),
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
      );
    } else if (user != null) {
      queryFilter = Filter.or(
        Filter('uid', isEqualTo: user.uid),
        Filter('employeeId', isEqualTo: user.uid),
        Filter('empId', isEqualTo: user.uid),
      );
    } else if (cleanEmpId.isNotEmpty) {
      queryFilter = Filter.or(
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
      );
    }

    if (queryFilter == null) return const Stream.empty();

    return _firestore.collection('attendance').where(queryFilter).snapshots().map((snapshot) {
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

  /// Stream company-wide Week Offs and Office Leaves from the 'attendance' collection.
  /// Maps 'YYYY-MM-DD' -> 'Week Off' | 'Office Leave'.
  Stream<Map<String, String>> watchCompanyWeekOffsAndOfficeLeaves() {
    if (Firebase.apps.isEmpty) return Stream.value(const {});

    return _firestore
        .collection('attendance')
        .where(
          Filter.or(
            Filter('isWeekOff', isEqualTo: true),
            Filter('status', isEqualTo: 'Week Off'),
            Filter('status', isEqualTo: 'Office Leave'),
          ),
        )
        .snapshots()
        .map((snapshot) {
      final Map<String, String> companyDays = {};

      for (final doc in snapshot.docs) {
        final id = doc.id;
        final data = doc.data();

        String? dateKey = data['date']?.toString() ?? data['dateKey']?.toString();
        if (dateKey == null || dateKey.isEmpty) {
          if (id.startsWith('week_off_')) {
            dateKey = id.replaceFirst('week_off_', '');
          } else if (id.startsWith('office_leave_')) {
            dateKey = id.replaceFirst('office_leave_', '');
          }
        }

        if (dateKey != null && dateKey.trim().isNotEmpty) {
          final title = (data['title'] ?? data['leaveType'] ?? data['type'] ?? data['status'] ?? '').toString().toLowerCase();
          final bool isOffice = id.startsWith('office_leave_') ||
              data['status'] == 'Office Leave' ||
              title.contains('office');

          companyDays[dateKey.trim()] = isOffice ? 'Office Leave' : 'Week Off';
        }
      }

      return companyDays;
    }).handleError((e) {
      debugPrint('[AttendanceService] Error watching company week offs/leaves: $e');
      return <String, String>{};
    });
  }

  /// Fetch company-wide Week Offs and Office Leaves once
  Future<Map<String, String>> getCompanyWeekOffsAndOfficeLeaves() async {
    if (Firebase.apps.isEmpty) return const {};
    try {
      final snapshot = await _firestore
          .collection('attendance')
          .where(
            Filter.or(
              Filter('isWeekOff', isEqualTo: true),
              Filter('status', isEqualTo: 'Week Off'),
              Filter('status', isEqualTo: 'Office Leave'),
            ),
          )
          .get();

      final Map<String, String> companyDays = {};
      for (final doc in snapshot.docs) {
        final id = doc.id;
        final data = doc.data();
        String? dateKey = data['date']?.toString() ?? data['dateKey']?.toString();
        if (dateKey == null || dateKey.isEmpty) {
          if (id.startsWith('week_off_')) {
            dateKey = id.replaceFirst('week_off_', '');
          } else if (id.startsWith('office_leave_')) {
            dateKey = id.replaceFirst('office_leave_', '');
          }
        }
        if (dateKey != null && dateKey.trim().isNotEmpty) {
          final title = (data['title'] ?? data['leaveType'] ?? data['type'] ?? data['status'] ?? '').toString().toLowerCase();
          final bool isOffice = id.startsWith('office_leave_') ||
              data['status'] == 'Office Leave' ||
              title.contains('office');
          companyDays[dateKey.trim()] = isOffice ? 'Office Leave' : 'Week Off';
        }
      }
      return companyDays;
    } catch (e) {
      debugPrint('[AttendanceService] Error fetching company week offs/leaves: $e');
      return const {};
    }
  }

  /// Stream company leave document details (message, reason, title) mapped by dateKey
  Stream<Map<String, Map<String, dynamic>>> watchCompanyLeaveDetails() {
    if (Firebase.apps.isEmpty) return Stream.value(const {});

    return _firestore
        .collection('attendance')
        .where(
          Filter.or(
            Filter('isWeekOff', isEqualTo: true),
            Filter('status', isEqualTo: 'Week Off'),
            Filter('status', isEqualTo: 'Office Leave'),
            Filter('status', isEqualTo: 'Public Holiday'),
            Filter('status', isEqualTo: 'Emergency Leave'),
            Filter('status', isEqualTo: 'Custom Leave'),
            Filter('isCompanyLeave', isEqualTo: true),
          ),
        )
        .snapshots()
        .map((snapshot) {
      final Map<String, Map<String, dynamic>> detailsMap = {};
      for (final doc in snapshot.docs) {
        final id = doc.id;
        final data = doc.data();
        String? dateKey = data['date']?.toString() ?? data['dateKey']?.toString();
        if (dateKey == null || dateKey.isEmpty) {
          final match = RegExp(r'\d{4}-\d{2}-\d{2}').firstMatch(id);
          if (match != null) dateKey = match.group(0);
        }
        if (dateKey != null && dateKey.trim().isNotEmpty) {
          detailsMap[dateKey.trim()] = data;
        }
      }
      return detailsMap;
    }).handleError((e) {
      debugPrint('[AttendanceService] Error watching company leave details: $e');
      return <String, Map<String, dynamic>>{};
    });
  }

  /// Submit a multi-date leave request for an employee.
  /// Prevents duplicate leave requests for the same date.
  /// Saves to 'leave_requests' and registers in 'attendance' for each date.
  Future<AttendanceActionResult> submitMultiDateLeaveRequest({
    required String employeeId,
    required List<String> selectedDates, // List of YYYY-MM-DD
    required String leaveType,
    required String reason,
    String? designation,
  }) async {
    final cleanEmpId = employeeId.trim();
    final cleanReason = reason.trim();

    if (cleanEmpId.isEmpty) {
      return AttendanceActionResult.fail(message: 'Employee ID is required.');
    }
    if (selectedDates.isEmpty) {
      return AttendanceActionResult.fail(
        message: 'Please select at least one date for your leave request.',
      );
    }
    if (cleanReason.isEmpty) {
      return AttendanceActionResult.fail(
        message: 'Please enter a reason or message for your leave request.',
      );
    }

    // Sort dates chronologically
    final sortedDates = List<String>.from(selectedDates)..sort();

    // Enforce that leave cannot be requested for past dates
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final dateKey in sortedDates) {
      final parsed = DateTime.tryParse(dateKey);
      if (parsed != null) {
        final dateOnly = DateTime(parsed.year, parsed.month, parsed.day);
        if (dateOnly.isBefore(today)) {
          return AttendanceActionResult.fail(
            message:
                'Leave requests cannot be submitted for past dates. $dateKey is a past date.',
          );
        }
      }
    }

    try {
      final user = _auth.currentUser;
      final empName = await resolveCurrentEmployeeName();
      final empDesignation = (designation != null && designation.trim().isNotEmpty)
          ? designation.trim()
          : await resolveCurrentEmployeeDesignation();

      // 1. Check for existing leave requests to prevent duplicates
      final existingLeavesSnapshot = await _firestore
          .collection('leave_requests')
          .where(
            user != null
                ? Filter.or(
                    Filter('employeeId', isEqualTo: cleanEmpId),
                    Filter('empId', isEqualTo: cleanEmpId),
                    Filter('userId', isEqualTo: user.uid),
                    Filter('uid', isEqualTo: user.uid),
                  )
                : Filter.or(
                    Filter('employeeId', isEqualTo: cleanEmpId),
                    Filter('empId', isEqualTo: cleanEmpId),
                  ),
          )
          .get();

      for (final doc in existingLeavesSnapshot.docs) {
        final data = doc.data();
        final status = (data['status']?.toString() ?? 'Pending').toLowerCase();
        // Ignore rejected requests
        if (status == 'rejected') continue;

        final rawDates = data['selectedDates'] ?? data['dates'];
        final List<String> docDates = [];
        if (rawDates is List) {
          docDates.addAll(rawDates.map((e) => e.toString()));
        }
        if (data['date'] != null && data['date'].toString().isNotEmpty) {
          docDates.add(data['date'].toString());
        }

        for (final date in sortedDates) {
          if (docDates.contains(date)) {
            final formattedDate = date;
            return AttendanceActionResult.fail(
              message:
                  'A leave request already exists for $formattedDate (${data['status'] ?? "Pending"}). Please unselect it.',
            );
          }
        }
      }

      // 2. Create the unified leave request document in 'leave_requests'
      final docRef = _firestore.collection('leave_requests').doc();
      final nowTimestamp = FieldValue.serverTimestamp();

      await docRef.set({
        'id': docRef.id,
        'userId': user?.uid ?? '',
        'uid': user?.uid ?? '',
        'employeeId': cleanEmpId,
        'empId': cleanEmpId,
        'employeeName': empName,
        'Username': empName,
        'name': empName,
        'designation': empDesignation,
        'position': empDesignation,
        'selectedDates': sortedDates,
        'dates': sortedDates,
        'date': sortedDates.first,
        'totalDays': sortedDates.length,
        'leaveType': leaveType,
        'reason': cleanReason,
        'message': cleanReason,
        'status': 'Pending',
        'createdAt': nowTimestamp,
        'appliedAt': nowTimestamp,
        'timestamp': nowTimestamp,
      });

      // 3. Register each date in 'attendance' collection
      for (final date in sortedDates) {
        final attendanceId = getAttendanceId(cleanEmpId, date);
        final attendanceDoc =
            await _firestore.collection('attendance').doc(attendanceId).get();

        if (!attendanceDoc.exists) {
          await _firestore.collection('attendance').doc(attendanceId).set({
            'employeeId': cleanEmpId,
            'empId': cleanEmpId,
            'uid': user?.uid ?? '',
            'date': date,
            'status': 'Leave',
            'leaveType': leaveType,
            'leaveReason': cleanReason,
            'leaveStatus': 'Pending',
            'workingHours': '0h 0m',
            'createdAt': nowTimestamp,
          }, SetOptions(merge: true));
        } else {
          final currentStatus = attendanceDoc
              .data()?['status']
              ?.toString()
              .toLowerCase();
          final hasCheckIn = attendanceDoc.data()?['checkInTime'] != null ||
              attendanceDoc.data()?['checkIn'] != null;
          const protectedStatuses = {
            'present',
            'full day',
            'half day',
            'working',
            'on break',
          };
          if (!hasCheckIn && !protectedStatuses.contains(currentStatus)) {
            await _firestore.collection('attendance').doc(attendanceId).set({
              'status': 'Leave',
              'leaveType': leaveType,
              'leaveReason': cleanReason,
              'leaveStatus': 'Pending',
              'updatedAt': nowTimestamp,
            }, SetOptions(merge: true));
          }
        }
      }

      try {
        await NotificationService.instance.showLeaveRequestSubmittedNotification(
          formattedDate: sortedDates.join(', '),
          leaveId: docRef.id,
          leaveType: leaveType,
          employeeId: cleanEmpId,
          employeeName: empName,
        );
      } catch (e) {
        debugPrint('[AttendanceService] Notification error: $e');
      }

      return AttendanceActionResult.ok(
        message:
            'Leave request for ${sortedDates.length} ${sortedDates.length == 1 ? "day" : "days"} submitted successfully!',
        data: docRef.id,
      );
    } catch (e) {
      debugPrint('Error submitting multi-date leave request: $e');
      return AttendanceActionResult.fail(
        message: 'Failed to submit leave request: $e',
      );
    }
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
      final empName = await resolveCurrentEmployeeName();

      // 1. Generate unique request ID so multiple requests/messages can be saved separately for the same date
      final docRef = _firestore.collection('leave_requests').doc();
      await docRef.set({
        'id': docRef.id,
        'employeeId': cleanEmpId,
        'empId': cleanEmpId,
        'employeeName': empName,
        'Username': empName,
        'name': empName,
        'date': cleanDate,
        'leaveType': leaveType,
        'reason': reason.trim(),
        'message': reason.trim(),
        'status': 'Pending',
        'appliedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'userId': user?.uid ?? '',
        'uid': user?.uid ?? '',
      });

      // 2. Also register in 'attendance' collection so calendar & attendance queries see this day marked as Leave
      final attendanceDoc = await _firestore
          .collection('attendance')
          .doc(attendanceId)
          .get();

      if (!attendanceDoc.exists) {
        await _firestore.collection('attendance').doc(attendanceId).set({
          'employeeId': cleanEmpId,
          'empId': cleanEmpId,
          'uid': user?.uid ?? '',
          'date': cleanDate,
          'status': 'Leave',
          'leaveType': leaveType,
          'leaveReason': reason.trim(),
          'leaveStatus': 'Pending',
          'workingHours': '0h 0m',
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else {
        // If already exists, update status to Leave only if no attendance punch/status is recorded
        final currentStatus = attendanceDoc
            .data()?['status']
            ?.toString()
            .toLowerCase();
        final hasCheckIn = attendanceDoc.data()?['checkInTime'] != null ||
            attendanceDoc.data()?['checkIn'] != null;
        const protectedStatuses = {
          'present',
          'full day',
          'half day',
          'working',
          'on break',
        };
        if (!hasCheckIn && !protectedStatuses.contains(currentStatus)) {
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

  /// Update an existing leave request message or type (Pending requests only)
  Future<AttendanceActionResult> updateLeaveRequest({
    required String requestId,
    required String employeeId,
    required String date,
    required String leaveType,
    required String reason,
  }) async {
    final cleanEmpId = employeeId.trim();
    final cleanDate = date.trim();
    final cleanReason = reason.trim();

    try {
      final docRef = _firestore.collection('leave_requests').doc(requestId);
      final docSnap = await docRef.get();
      if (!docSnap.exists) {
        return AttendanceActionResult.fail(message: 'Leave request not found.');
      }

      final data = docSnap.data() ?? {};
      final currentStatus = (data['status'] ?? 'Pending').toString();
      if (currentStatus.toLowerCase() != 'pending') {
        return AttendanceActionResult.fail(
          message:
              'This leave request has been $currentStatus by Admin and cannot be edited. It is now read-only.',
        );
      }

      // 1. Update the specific leave request document while maintaining Pending status
      await docRef.update({
        'leaveType': leaveType,
        'reason': cleanReason,
        'message': cleanReason,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 2. Also update attendance doc summary for all dates associated with this leave
      final rawDates = data['selectedDates'] ?? data['dates'];
      final List<String> datesToUpdate = [];
      if (rawDates is List && rawDates.isNotEmpty) {
        datesToUpdate.addAll(rawDates.map((e) => e.toString()));
      } else if (cleanDate.isNotEmpty) {
        datesToUpdate.add(cleanDate);
      }

      for (final d in datesToUpdate) {
        final targetAttId = getAttendanceId(cleanEmpId, d.trim());
        final attendanceDoc = await _firestore
            .collection('attendance')
            .doc(targetAttId)
            .get();
        if (attendanceDoc.exists) {
          final attStatus = attendanceDoc.data()?['leaveStatus']?.toString() ?? '';
          if (attStatus.toLowerCase() == 'pending') {
            await _firestore.collection('attendance').doc(targetAttId).set({
              'leaveType': leaveType,
              'leaveReason': cleanReason,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          }
        }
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

  /// Delete an existing leave request (Pending requests only)
  Future<AttendanceActionResult> deleteLeaveRequest({
    required String requestId,
    required String employeeId,
    required String date,
  }) async {
    try {
      final docRef = _firestore.collection('leave_requests').doc(requestId);
      final docSnap = await docRef.get();
      if (!docSnap.exists) {
        return AttendanceActionResult.fail(message: 'Leave request not found.');
      }

      final data = docSnap.data() ?? {};
      final currentStatus = (data['status'] ?? 'Pending').toString();
      if (currentStatus.toLowerCase() != 'pending') {
        return AttendanceActionResult.fail(
          message:
              'Finalized leave requests ($currentStatus) cannot be deleted.',
        );
      }

      await docRef.delete();

      // Clean up attendance records for all dates if they were merely pending leave
      final cleanEmpId = employeeId.trim();
      final cleanDate = date.trim();
      final rawDates = data['selectedDates'] ?? data['dates'];
      final List<String> datesToClean = [];
      if (rawDates is List && rawDates.isNotEmpty) {
        datesToClean.addAll(rawDates.map((e) => e.toString()));
      } else if (cleanDate.isNotEmpty) {
        datesToClean.add(cleanDate);
      }

      for (final d in datesToClean) {
        final targetAttId = getAttendanceId(cleanEmpId, d.trim());
        final attDoc = await _firestore.collection('attendance').doc(targetAttId).get();
        if (attDoc.exists) {
          final attData = attDoc.data() ?? {};
          final hasCheckIn = attData['checkInTime'] != null || attData['checkIn'] != null;
          if (!hasCheckIn &&
              attData['status'] == 'Leave' &&
              (attData['leaveStatus'] ?? 'Pending') == 'Pending') {
            await _firestore.collection('attendance').doc(targetAttId).delete();
          }
        }
      }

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

  /// Helper checking current user's Firestore role for defense-in-depth.
  /// Real authorization MUST be enforced by Firestore rules / backend.
  Future<bool> _hasAdminOrManagerRole() async {
    final user = _auth.currentUser;
    if (user == null || Firebase.apps.isEmpty) return false;
    final doc = await _firestore.collection('users').doc(user.uid).get();
    final role = doc.data()?['role']?.toString().toLowerCase().trim();
    return role == 'admin' || role == 'manager';
  }

  /// Admin method: Approve a leave request and update associated attendance records.
  ///
  /// Deprecated for employee client usage: move leave approvals strictly to the
  /// admin app / trusted backend Cloud Function.
  @Deprecated('Admin-only operation; enforce via backend / admin app.')
  Future<AttendanceActionResult> approveLeaveRequest({
    required String requestId,
    String? adminComment,
    String? reviewedBy,
  }) async {
    try {
      if (!await _hasAdminOrManagerRole()) {
        return AttendanceActionResult.fail(
          message: 'Unauthorized: Only admin or manager accounts can approve leave requests.',
        );
      }
      final docRef = _firestore.collection('leave_requests').doc(requestId);
      final doc = await docRef.get();
      if (!doc.exists) {
        return AttendanceActionResult.fail(message: 'Leave request not found.');
      }
      final data = doc.data()!;
      final nowTimestamp = FieldValue.serverTimestamp();
      await docRef.update({
        'status': 'Approved',
        if (adminComment != null) 'adminComment': adminComment.trim(),
        if (reviewedBy != null) 'reviewedBy': reviewedBy.trim(),
        'reviewedAt': nowTimestamp,
        'approvedAt': nowTimestamp,
        'updatedAt': nowTimestamp,
      });

      // Update attendance records for each date
      final cleanEmpId = data['employeeId']?.toString() ?? data['empId']?.toString() ?? '';
      final rawDates = data['selectedDates'] ?? data['dates'];
      final List<String> docDates = [];
      if (rawDates is List) {
        docDates.addAll(rawDates.map((e) => e.toString()));
      } else if (data['date'] != null) {
        docDates.add(data['date'].toString());
      }

      for (final date in docDates) {
        if (cleanEmpId.isNotEmpty) {
          final attId = getAttendanceId(cleanEmpId, date);
          await _firestore.collection('attendance').doc(attId).set({
            'status': 'Leave',
            'leaveStatus': 'Approved',
            'leaveType': data['leaveType'] ?? 'Leave',
            'updatedAt': nowTimestamp,
          }, SetOptions(merge: true));
        }
      }

      return AttendanceActionResult.ok(message: 'Leave request approved successfully.');
    } catch (e) {
      debugPrint('Error approving leave request: $e');
      return AttendanceActionResult.fail(message: 'Failed to approve leave request: $e');
    }
  }

  /// Admin method: Reject a leave request and update associated attendance records.
  ///
  /// Deprecated for employee client usage: move leave rejections strictly to the
  /// admin app / trusted backend Cloud Function.
  @Deprecated('Admin-only operation; enforce via backend / admin app.')
  Future<AttendanceActionResult> rejectLeaveRequest({
    required String requestId,
    required String rejectionReason,
    String? reviewedBy,
  }) async {
    try {
      if (!await _hasAdminOrManagerRole()) {
        return AttendanceActionResult.fail(
          message: 'Unauthorized: Only admin or manager accounts can reject leave requests.',
        );
      }
      final docRef = _firestore.collection('leave_requests').doc(requestId);
      final doc = await docRef.get();
      if (!doc.exists) {
        return AttendanceActionResult.fail(message: 'Leave request not found.');
      }
      final data = doc.data()!;
      final nowTimestamp = FieldValue.serverTimestamp();
      await docRef.update({
        'status': 'Rejected',
        'rejectionReason': rejectionReason.trim(),
        'adminComment': rejectionReason.trim(),
        if (reviewedBy != null) 'reviewedBy': reviewedBy.trim(),
        'reviewedAt': nowTimestamp,
        'rejectedAt': nowTimestamp,
        'updatedAt': nowTimestamp,
      });

      // Update attendance records for each date
      final cleanEmpId = data['employeeId']?.toString() ?? data['empId']?.toString() ?? '';
      final rawDates = data['selectedDates'] ?? data['dates'];
      final List<String> docDates = [];
      if (rawDates is List) {
        docDates.addAll(rawDates.map((e) => e.toString()));
      } else if (data['date'] != null) {
        docDates.add(data['date'].toString());
      }

      for (final date in docDates) {
        if (cleanEmpId.isNotEmpty) {
          final attId = getAttendanceId(cleanEmpId, date);
          await _firestore.collection('attendance').doc(attId).set({
            'leaveStatus': 'Rejected',
            'rejectionReason': rejectionReason.trim(),
            'updatedAt': nowTimestamp,
          }, SetOptions(merge: true));
        }
      }

      return AttendanceActionResult.ok(message: 'Leave request rejected successfully.');
    } catch (e) {
      debugPrint('Error rejecting leave request: $e');
      return AttendanceActionResult.fail(message: 'Failed to reject leave request: $e');
    }
  }

  /// Watch employee's leave requests stream
  Stream<List<LeaveRequest>> watchLeaveRequests(String employeeId) {
    if (Firebase.apps.isEmpty) return const Stream.empty();
    final user = _auth.currentUser;
    final cleanEmpId = employeeId.trim();

    Filter? leaveFilter;
    if (user != null && cleanEmpId.isNotEmpty && cleanEmpId != user.uid) {
      leaveFilter = Filter.or(
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
        Filter('userId', isEqualTo: user.uid),
        Filter('uid', isEqualTo: user.uid),
      );
    } else if (user != null) {
      leaveFilter = Filter.or(
        Filter('userId', isEqualTo: user.uid),
        Filter('uid', isEqualTo: user.uid),
        Filter('employeeId', isEqualTo: user.uid),
        Filter('empId', isEqualTo: user.uid),
      );
    } else if (cleanEmpId.isNotEmpty) {
      leaveFilter = Filter.or(
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
      );
    }

    if (leaveFilter == null) return const Stream.empty();

    return _firestore
        .collection('leave_requests')
        .where(leaveFilter)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => LeaveRequest.fromFirestore(doc))
              .toList();
          list.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
          return list;
        });
  }

  /// Explicitly re-fetch attendance records from server to refresh local Firestore cache
  Future<void> refreshAttendanceHistory([String? employeeId]) async {
    if (Firebase.apps.isEmpty) return;
    final user = _auth.currentUser;
    final cleanEmpId = employeeId?.trim() ?? '';

    Filter? queryFilter;
    if (user != null && cleanEmpId.isNotEmpty && cleanEmpId != user.uid) {
      queryFilter = Filter.or(
        Filter('uid', isEqualTo: user.uid),
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
      );
    } else if (user != null) {
      queryFilter = Filter.or(
        Filter('uid', isEqualTo: user.uid),
        Filter('employeeId', isEqualTo: user.uid),
        Filter('empId', isEqualTo: user.uid),
      );
    } else if (cleanEmpId.isNotEmpty) {
      queryFilter = Filter.or(
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
      );
    }

    if (queryFilter != null) {
      await _firestore
          .collection('attendance')
          .where(queryFilter)
          .get(const GetOptions(source: Source.serverAndCache));
    }
  }

  /// Explicitly re-fetch leave requests from server to refresh local Firestore cache
  Future<void> refreshLeaveRequests(String employeeId) async {
    if (Firebase.apps.isEmpty) return;
    final user = _auth.currentUser;
    final cleanEmpId = employeeId.trim();

    Filter? leaveFilter;
    if (user != null && cleanEmpId.isNotEmpty && cleanEmpId != user.uid) {
      leaveFilter = Filter.or(
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
        Filter('userId', isEqualTo: user.uid),
        Filter('uid', isEqualTo: user.uid),
      );
    } else if (user != null) {
      leaveFilter = Filter.or(
        Filter('userId', isEqualTo: user.uid),
        Filter('uid', isEqualTo: user.uid),
        Filter('employeeId', isEqualTo: user.uid),
        Filter('empId', isEqualTo: user.uid),
      );
    } else if (cleanEmpId.isNotEmpty) {
      leaveFilter = Filter.or(
        Filter('employeeId', isEqualTo: cleanEmpId),
        Filter('empId', isEqualTo: cleanEmpId),
      );
    }

    if (leaveFilter != null) {
      await _firestore
          .collection('leave_requests')
          .where(leaveFilter)
          .get(const GetOptions(source: Source.serverAndCache));
    }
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
