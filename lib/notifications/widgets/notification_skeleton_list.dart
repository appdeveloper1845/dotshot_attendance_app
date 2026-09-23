import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/notification_model.dart';
import 'notification_card.dart';

class NotificationSkeletonList extends StatelessWidget {
  static const List<NotificationModel> _dummyList = [
    NotificationModel(
      id: 'dummy_1',
      title: 'Attendance Checked In',
      message: 'Your punch-in was recorded successfully for today.',
      time: 'Just now',
      isRead: false,
      icon: Icons.login_rounded,
      iconColor: Color(0xFF10B981),
    ),
    NotificationModel(
      id: 'dummy_2',
      title: 'Task Assigned',
      message: 'New task assigned: Implement centralized notifications.',
      time: '10m ago',
      isRead: false,
      icon: Icons.assignment_turned_in_rounded,
      iconColor: Color(0xFF3B82F6),
    ),
    NotificationModel(
      id: 'dummy_3',
      title: 'Leave Request Approved',
      message: 'Your leave application has been approved by admin.',
      time: '1h ago',
      isRead: true,
      icon: Icons.event_available_rounded,
      iconColor: Color(0xFF6366F1),
    ),
    NotificationModel(
      id: 'dummy_4',
      title: 'Daily EOD Report Submitted',
      message: 'Your end of day report was submitted successfully.',
      time: '1d ago',
      isRead: true,
      icon: Icons.send_rounded,
      iconColor: Color(0xFF14B8A6),
    ),
  ];

  const NotificationSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
        itemCount: _dummyList.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          return NotificationCard(item: _dummyList[index]);
        },
      ),
    );
  }
}
