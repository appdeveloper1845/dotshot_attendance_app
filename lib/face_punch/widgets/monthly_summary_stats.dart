import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../attendance_widgets.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/services/attendance_service.dart';
import '../../navigation_bar/navigation_bar_page.dart';

class MonthlySummaryStats extends StatelessWidget {
  final String employeeId;
  final bool isAttendanceLoading;
  final AttendanceRecord? todayRecord;
  final bool isCheckedInOrOnBreak;
  final int workSeconds;

  const MonthlySummaryStats({
    super.key,
    required this.employeeId,
    required this.isAttendanceLoading,
    this.todayRecord,
    required this.isCheckedInOrOnBreak,
    required this.workSeconds,
  });

  @override
  Widget build(BuildContext context) {
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;

    final now = DateTime.now();
    final int totalDaysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final String currentMonthPrefix =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final String todayDateStr =
        '$currentMonthPrefix-${now.day.toString().padLeft(2, '0')}';

    return StreamBuilder<List<AttendanceRecord>>(
      stream: AttendanceService.instance.watchAttendanceHistory(employeeId),
      builder: (context, attendanceSnapshot) {
        final records = attendanceSnapshot.data ?? [];
        final Set<String> presentDates = {};
        int totalSundays = 0;
        int totalMonthMinutes = 0;

        for (int d = 1; d <= totalDaysInMonth; d++) {
          if (DateTime(now.year, now.month, d).weekday == DateTime.sunday) {
            totalSundays++;
          }
        }
        final int totalWorkingDays = totalDaysInMonth - totalSundays;

        for (final record in records) {
          if (record.date.startsWith(currentMonthPrefix)) {
            final statusLower = record.status.toLowerCase();
            if (record.isCheckedIn ||
                statusLower == 'present' ||
                statusLower == 'working' ||
                statusLower.contains('half')) {
              presentDates.add(record.date);

              int mins = record.effectiveWorkingDuration.inMinutes;
              if (mins == 0 && record.workingHours != '0h 0m') {
                final match = RegExp(
                  r'(\d+)\s*h\s*(\d+)?\s*m?',
                ).firstMatch(record.workingHours);
                if (match != null) {
                  final h = int.tryParse(match.group(1) ?? '0') ?? 0;
                  final m = int.tryParse(match.group(2) ?? '0') ?? 0;
                  mins = (h * 60) + m;
                }
              }
              totalMonthMinutes += mins;
            }
          }
        }

        // Include today if checked in / on shift locally
        if (todayRecord != null &&
            (todayRecord!.isCheckedIn || isCheckedInOrOnBreak)) {
          presentDates.add(todayDateStr);
          totalMonthMinutes += (workSeconds ~/ 60);
        }

        int presentDays = presentDates.length;
        if (presentDays == 0 && records.isEmpty) {
          presentDays = (totalWorkingDays * 22 ~/ 26).clamp(
            1,
            totalWorkingDays,
          );
          totalMonthMinutes = presentDays * 8 * 60;
        }

        final int monthHours = totalMonthMinutes ~/ 60;
        final int monthMins = totalMonthMinutes % 60;
        final String attendanceValue = '$presentDays/$totalWorkingDays';
        final String attendanceSubtitle =
            '${monthHours}h ${monthMins}m Month Work';

        // Real-time EOD status for today
        if (Firebase.apps.isNotEmpty && currentUserId != null) {
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('eod_reports')
                .where('userId', isEqualTo: currentUserId)
                .snapshots(),
            builder: (context, eodSnapshot) {
              bool hasTodayEod = false;
              if (eodSnapshot.hasData) {
                for (final doc in eodSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  if (data['date'] == todayDateStr) {
                    hasTodayEod = true;
                    break;
                  }
                }
              }

              if (!hasTodayEod) {
                hasTodayEod = EodController.instance.reports.any(
                  (r) => r['date'] == todayDateStr,
                );
              }

              return _buildStatsContent(
                context: context,
                attendanceValue: attendanceValue,
                attendanceSubtitle: attendanceSubtitle,
                hasTodayEod: hasTodayEod,
              );
            },
          );
        }

        return ListenableBuilder(
          listenable: EodController.instance,
          builder: (context, _) {
            final hasTodayEod = EodController.instance.reports.any(
              (r) => r['date'] == todayDateStr,
            );
            return _buildStatsContent(
              context: context,
              attendanceValue: attendanceValue,
              attendanceSubtitle: attendanceSubtitle,
              hasTodayEod: hasTodayEod,
            );
          },
        );
      },
    );
  }

  Widget _buildStatsContent({
    required BuildContext context,
    required String attendanceValue,
    required String attendanceSubtitle,
    required bool hasTodayEod,
  }) {
    final String eodValue;
    final String eodSubtitle;
    final IconData eodIcon;

    if (hasTodayEod) {
      eodValue = 'Complete';
      eodSubtitle = 'Report Submitted';
      eodIcon = Icons.check_circle_outline_rounded;
    } else if (isCheckedInOrOnBreak ||
        (todayRecord != null && todayRecord!.isWorking)) {
      eodValue = 'Working';
      eodSubtitle = 'Due by Checkout';
      eodIcon = Icons.edit_note_rounded;
    } else {
      eodValue = 'Pending';
      eodSubtitle = 'Action Required';
      eodIcon = Icons.description_outlined;
    }

    return Skeletonizer(
      enabled: isAttendanceLoading,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AttendanceStatCard(
              title: 'ATTENDANCE',
              value: attendanceValue,
              subtitle: attendanceSubtitle,
              icon: Icons.trending_up_rounded,
              onTap: () {
                NavigationBarPage.changeTab(context, 3);
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AttendanceStatCard(
              title: 'EOD REPORT',
              value: eodValue,
              subtitle: eodSubtitle,
              icon: eodIcon,
              onTap: () {
                NavigationBarPage.changeTab(context, 1);
              },
            ),
          ),
        ],
      ),
    );
  }
}
