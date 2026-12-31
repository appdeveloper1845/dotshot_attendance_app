import 'package:cloud_firestore/cloud_firestore.dart';

/// Allowed lifecycle states for an employee's monthly late arrival notice.
class LateArrivalStatus {
  LateArrivalStatus._();

  static const String pending = 'Pending';
  static const String approved = 'Approved';
  static const String rejected = 'Rejected';

  static String normalize(String? raw) {
    final value = raw?.trim().toLowerCase() ?? '';
    if (value == 'approved') return approved;
    if (value == 'rejected') return rejected;
    return pending;
  }
}

/// Centralized IST (UTC+05:30) date, month, and document-ID helpers for the
/// Late Arrival Message feature.
class LateArrivalIstUtils {
  LateArrivalIstUtils._();

  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Converts any [DateTime] instant into its wall-clock representation in IST
  /// (UTC+05:30). Returned [DateTime] uses UTC storage fields representing IST
  /// year/month/day/hour/minute/second so local device timezone never interferes.
  static DateTime toIst(DateTime dateTime) {
    return dateTime.toUtc().add(istOffset);
  }

  /// Current instant expressed in IST wall-clock components.
  static DateTime nowIst([DateTime? instant]) {
    return toIst(instant ?? DateTime.now());
  }

  /// Formats [instant] as `YYYY-MM-DD` in IST.
  static String getIstDateKey([DateTime? instant]) {
    final ist = nowIst(instant);
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Formats [instant] as `YYYY-MM` in IST.
  static String getIstMonthKey([DateTime? instant]) {
    final ist = nowIst(instant);
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// Builds the deterministic monthly Firestore document ID: `{uid}_{YYYY-MM}`.
  static String buildDocumentId(String uid, String monthKey) {
    return '${uid.trim()}_${monthKey.trim()}';
  }

  /// Checks whether [dateKey] matches today's date in IST.
  static bool isTodayIst(String dateKey, [DateTime? instant]) {
    return dateKey.trim() == getIstDateKey(instant);
  }

  /// Checks whether [monthKey] matches the current month in IST.
  static bool isCurrentMonthIst(String monthKey, [DateTime? instant]) {
    return monthKey.trim() == getIstMonthKey(instant);
  }

  /// Formats `YYYY-MM-DD` into a readable display string such as `30 Dec 2026`.
  static String formatDateKeyDisplay(String dateKey) {
    final parts = dateKey.trim().split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null && m >= 1 && m <= 12) {
        return '$d ${_monthsShort[m - 1]} $y';
      }
    }
    return dateKey;
  }

  /// Formats a [DateTime] instant into an IST date+time string such as
  /// `30 Dec 2026, 09:15 AM IST`.
  static String formatIstDateTime(DateTime instant) {
    final ist = toIst(instant);
    final month = _monthsShort[ist.month - 1];
    int hour = ist.hour;
    final period = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;
    final hStr = hour.toString().padLeft(2, '0');
    final mStr = ist.minute.toString().padLeft(2, '0');
    return '${ist.day} $month ${ist.year}, $hStr:$mStr $period IST';
  }

  /// Counts non-whitespace characters in [message].
  static int countNonWhitespaceChars(String message) {
    return message.replaceAll(RegExp(r'\s+'), '').length;
  }

  /// Builds a concise single-line preview for admin notification bodies.
  static String buildMessagePreview(String message, {int maxLength = 100}) {
    final collapsed = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= maxLength) return collapsed;
    return '${collapsed.substring(0, maxLength - 3).trimRight()}...';
  }
}

/// Firestore model for documents in `late_arrival_notices/{uid}_{YYYY-MM}`.
///
/// This is an informational/approval communication record only. Approving or
/// rejecting a notice must NOT automatically mutate attendance, leave, or
/// payroll records.
class LateArrivalNotice {
  static const String collectionName = 'late_arrival_notices';
  static const int minNonWhitespaceChars = 5;
  static const int maxMessageChars = 500;

  final String id;
  final String uid;
  final String employeeId;
  final String employeeName;
  final String message;
  final String dateKey; // YYYY-MM-DD (IST)
  final String monthKey; // YYYY-MM (IST)
  final String status; // 'Pending' | 'Approved' | 'Rejected'
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final String? adminResponse;

  const LateArrivalNotice({
    required this.id,
    required this.uid,
    required this.employeeId,
    required this.employeeName,
    required this.message,
    required this.dateKey,
    required this.monthKey,
    required this.status,
    this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.adminResponse,
  });

  bool get isPending => status == LateArrivalStatus.pending;
  bool get isApproved => status == LateArrivalStatus.approved;
  bool get isRejected => status == LateArrivalStatus.rejected;

  bool get hasAdminResponse =>
      adminResponse != null && adminResponse!.trim().isNotEmpty;

  factory LateArrivalNotice.fromMap(
    Map<String, dynamic> data, {
    required String docId,
  }) {
    DateTime? parseTimestamp(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    String? parseOptionalString(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      return str.isEmpty ? null : str;
    }

    return LateArrivalNotice(
      id: (data['id']?.toString().trim().isNotEmpty ?? false)
          ? data['id'].toString().trim()
          : docId,
      uid: data['uid']?.toString().trim() ?? '',
      employeeId: data['employeeId']?.toString().trim() ?? '',
      employeeName: data['employeeName']?.toString().trim() ?? '',
      message: data['message']?.toString() ?? '',
      dateKey: data['dateKey']?.toString().trim() ?? '',
      monthKey: data['monthKey']?.toString().trim() ?? '',
      status: LateArrivalStatus.normalize(data['status']?.toString()),
      submittedAt: parseTimestamp(data['submittedAt']),
      reviewedAt: parseTimestamp(data['reviewedAt']),
      reviewedBy: parseOptionalString(data['reviewedBy']),
      adminResponse: parseOptionalString(data['adminResponse']),
    );
  }

  factory LateArrivalNotice.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return LateArrivalNotice.fromMap(data, docId: doc.id);
  }

  /// Payload for initial employee document creation. Uses server timestamp and
  /// initializes all admin review fields to `null`.
  Map<String, dynamic> toCreateMap() {
    return {
      'id': id,
      'uid': uid,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'message': message,
      'dateKey': dateKey,
      'monthKey': monthKey,
      'status': LateArrivalStatus.pending,
      'submittedAt': FieldValue.serverTimestamp(),
      'reviewedAt': null,
      'reviewedBy': null,
      'adminResponse': null,
    };
  }

  /// Validates a prospective employee message against business rules.
  /// Returns an error string if invalid, or `null` if valid.
  static String? validateMessage(String rawMessage) {
    final trimmed = rawMessage.trim();
    if (trimmed.isEmpty) {
      return 'Please enter a message explaining why you are arriving late today.';
    }
    if (LateArrivalIstUtils.countNonWhitespaceChars(trimmed) <
        minNonWhitespaceChars) {
      return 'Please enter at least $minNonWhitespaceChars non-space characters.';
    }
    if (trimmed.length > maxMessageChars) {
      return 'Message cannot exceed $maxMessageChars characters.';
    }
    return null;
  }

  /// Returns a copy representing an admin review decision (used for testing and
  /// schema compatibility documentation; employee clients must never invoke
  /// Firestore updates with these fields).
  LateArrivalNotice copyWithReview({
    required String status,
    required String reviewedBy,
    required DateTime reviewedAt,
    String? adminResponse,
  }) {
    final normalized = LateArrivalStatus.normalize(status);
    if (normalized == LateArrivalStatus.rejected &&
        (adminResponse == null || adminResponse.trim().isEmpty)) {
      throw ArgumentError('A rejection explanation is required.');
    }
    return LateArrivalNotice(
      id: id,
      uid: uid,
      employeeId: employeeId,
      employeeName: employeeName,
      message: message,
      dateKey: dateKey,
      monthKey: monthKey,
      status: normalized,
      submittedAt: submittedAt,
      reviewedAt: reviewedAt,
      reviewedBy: reviewedBy,
      adminResponse:
          adminResponse?.trim().isEmpty == true ? null : adminResponse?.trim(),
    );
  }
}
