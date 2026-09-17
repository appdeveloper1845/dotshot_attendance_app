import 'package:flutter/material.dart';

class ActivityEvent {
  final String title;
  final DateTime time;
  final String subtitle;
  final IconData subtitleIcon;
  final String statusBadge;
  final Color statusColor;
  final IconData icon;
  final String? durationText;

  ActivityEvent({
    required this.title,
    required this.time,
    required this.subtitle,
    required this.subtitleIcon,
    required this.statusBadge,
    required this.statusColor,
    required this.icon,
    this.durationText,
  });
}
