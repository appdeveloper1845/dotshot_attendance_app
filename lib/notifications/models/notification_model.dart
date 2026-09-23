import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class NotificationModel {
  final String id;
  final String title;
  final String message;
  final String time;
  final bool isRead;
  final IconData icon;
  final Color iconColor;
  final String type;
  final DateTime? createdAt;
  final Map<String, dynamic>? data;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    this.isRead = false,
    required this.icon,
    required this.iconColor,
    this.type = 'general',
    this.createdAt,
    this.data,
  });

  /// Factory to instantiate [NotificationModel] from a Firestore document snapshot
  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final rawData = doc.data() as Map<String, dynamic>? ?? {};
    final type = (rawData['type'] ?? 'general').toString();

    DateTime? dt;
    final createdVal = rawData['createdAt'];
    if (createdVal is Timestamp) {
      dt = createdVal.toDate();
    } else if (createdVal is String) {
      dt = DateTime.tryParse(createdVal);
    } else if (createdVal is int) {
      dt = DateTime.fromMillisecondsSinceEpoch(createdVal);
    }

    final (icon, iconColor) = _resolveIconAndColor(type);

    return NotificationModel(
      id: doc.id,
      title: rawData['title']?.toString() ?? 'Notification',
      message: (rawData['message'] ?? rawData['body'] ?? '').toString(),
      time: _formatRelativeTime(dt),
      isRead: rawData['isRead'] == true,
      icon: icon,
      iconColor: iconColor,
      type: type,
      createdAt: dt,
      data: rawData['data'] is Map<String, dynamic>
          ? rawData['data'] as Map<String, dynamic>
          : null,
    );
  }

  static (IconData, Color) _resolveIconAndColor(String type) {
    switch (type) {
      case 'check_in':
        return (Icons.login_rounded, const Color(0xFF10B981));
      case 'check_out':
        return (Icons.logout_rounded, const Color(0xFFEF4444));
      case 'break_started':
        return (Icons.coffee_rounded, const Color(0xFFF59E0B));
      case 'work_resumed':
        return (Icons.play_circle_outline_rounded, const Color(0xFF10B981));
      case 'profile_updated':
        return (Icons.manage_accounts_rounded, const Color(0xFF8B5CF6));
      case 'task_added':
        return (Icons.assignment_turned_in_rounded, const Color(0xFF3B82F6));
      case 'task_updated':
        return (Icons.edit_note_rounded, const Color(0xFF0EA5E9));
      case 'leave_request':
        return (Icons.event_note_rounded, const Color(0xFFF97316));
      case 'leave_request_updated':
        return (Icons.event_available_rounded, const Color(0xFF6366F1));
      case 'eod':
      case 'eod_updated':
        return (Icons.edit_calendar_rounded, const Color(0xFF14B8A6));
      case 'eod_sent':
        return (Icons.send_rounded, const Color(0xFF06B6D4));
      case 'login':
        return (Icons.verified_user_rounded, const Color(0xFF10B981));
      case 'signup':
        return (Icons.person_add_alt_1_rounded, const Color(0xFF8B5CF6));
      case 'face_registration':
        return (Icons.face_retouching_natural_rounded, const Color(0xFF6366F1));
      case 'logout':
        return (Icons.logout_rounded, const Color(0xFFEF4444));
      default:
        return (Icons.notifications_active_rounded, const Color(0xFF3B82F6));
    }
  }

  bool get isFaceRegistration => type == 'face_registration';

  bool get isAttendance {
    final t = type.toLowerCase();
    return t == 'check_in' ||
        t == 'check_out' ||
        t == 'break_started' ||
        t == 'work_resumed' ||
        t.contains('attendance') ||
        t.contains('check_') ||
        t.contains('break');
  }

  bool get isTasks {
    final t = type.toLowerCase();
    return t == 'task_added' || t == 'task_updated' || t.contains('task');
  }

  bool get isLeaves {
    final t = type.toLowerCase();
    return t == 'leave_request' ||
        t == 'leave_request_updated' ||
        t.contains('leave');
  }

  bool get isEod {
    final t = type.toLowerCase();
    return t == 'eod_updated' ||
        t == 'eod_sent' ||
        t == 'eod' ||
        t.contains('eod');
  }

  static String _formatRelativeTime(DateTime? dateTime) {
    if (dateTime == null) return 'Recent';
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.isNegative || difference.inSeconds < 45) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      const months = [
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
      final month = months[dateTime.month - 1];
      final day = dateTime.day;
      final hour = dateTime.hour > 12
          ? dateTime.hour - 12
          : (dateTime.hour == 0 ? 12 : dateTime.hour);
      final minute = dateTime.minute.toString().padLeft(2, '0');
      final period = dateTime.hour >= 12 ? 'PM' : 'AM';
      return '$day $month, $hour:$minute $period';
    }
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type,
      'isRead': isRead,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'data': ?data,
    };
  }

  NotificationModel copyWith({
    String? id,
    String? title,
    String? message,
    String? time,
    bool? isRead,
    IconData? icon,
    Color? iconColor,
    String? type,
    DateTime? createdAt,
    Map<String, dynamic>? data,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      time: time ?? this.time,
      isRead: isRead ?? this.isRead,
      icon: icon ?? this.icon,
      iconColor: iconColor ?? this.iconColor,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      data: data ?? this.data,
    );
  }
}
