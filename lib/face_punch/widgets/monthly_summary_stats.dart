import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../attendance_widgets.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/services/attendance_service.dart';
import '../../navigation_bar/navigation_bar_page.dart';

class MonthlySummaryStats extends StatefulWidget {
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
  State<MonthlySummaryStats> createState() => _MonthlySummaryStatsState();
}

class _MonthlySummaryStatsState extends State<MonthlySummaryStats> {
  Stream<List<AttendanceRecord>>? _attendanceStream;
  Stream<QuerySnapshot>? _eodStream;
  String? _cachedEmployeeId;
  String? _cachedUserId;

  void _ensureStreams(String? currentUserId) {
    if (_cachedEmployeeId != widget.employeeId || _attendanceStream == null) {
      _cachedEmployeeId = widget.employeeId;
      _attendanceStream =
          AttendanceService.instance.watchAttendanceHistory(widget.employeeId);
    }

    if (Firebase.apps.isNotEmpty && currentUserId != null) {
      if (_cachedUserId != currentUserId || _eodStream == null) {
        _cachedUserId = currentUserId;
        _eodStream = FirebaseFirestore.instance
            .collection('eod_reports')
            .where('userId', isEqualTo: currentUserId)
            .snapshots();
      }
    } else {
      _cachedUserId = null;
      _eodStream = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;
    _ensureStreams(currentUserId);

    final now = DateTime.now();
    final int totalDaysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final String currentMonthPrefix =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final String todayDateStr =
        '$currentMonthPrefix-${now.day.toString().padLeft(2, '0')}';

    return StreamBuilder<List<AttendanceRecord>>(
      stream: _attendanceStream,
      builder: (context, attendanceSnapshot) {
        final records = attendanceSnapshot.data ?? [];
        final Set<String> presentDates = {};
        int totalSundays = 0;
        int totalMonthMinutes = 0;
        int todayFirestoreMinutes = 0;
        int unverifiedAutoMinutes = 0;
        int forgotCheckoutDays = 0;
        bool todayIsAutoCheckout = false;

        for (int d = 1; d <= totalDaysInMonth; d++) {
          if (DateTime(now.year, now.month, d).weekday == DateTime.sunday) {
            totalSundays++;
          }
        }
        final int totalWorkingDays = totalDaysInMonth - totalSundays;

        int extractMinutes(AttendanceRecord record) {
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
          return mins;
        }

        for (final record in records) {
          if (record.date.startsWith(currentMonthPrefix)) {
            if (record.isForgotCheckout) {
              // Exclude automatic checkout duration from verified monthly totals.
              forgotCheckoutDays++;
              unverifiedAutoMinutes += extractMinutes(record);
              if (record.date == todayDateStr) {
                todayIsAutoCheckout = true;
              }
              continue;
            }

            final statusLower = record.status.toLowerCase();
            if (record.isCheckedIn ||
                statusLower == 'present' ||
                statusLower == 'working' ||
                statusLower.contains('half')) {
              presentDates.add(record.date);
              final mins = extractMinutes(record);
              if (record.date == todayDateStr) {
                todayFirestoreMinutes = mins;
              } else {
                totalMonthMinutes += mins;
              }
            }
          }
        }

        // Include today only when it is NOT an auto-checkout record.
        if (widget.todayRecord != null && widget.todayRecord!.isForgotCheckout) {
          if (!todayIsAutoCheckout) {
            forgotCheckoutDays++;
            unverifiedAutoMinutes += extractMinutes(widget.todayRecord!);
          }
        } else if (widget.todayRecord != null &&
            (widget.todayRecord!.isCheckedIn || widget.isCheckedInOrOnBreak)) {
          presentDates.add(todayDateStr);
          final liveMins = widget.workSeconds ~/ 60;
          totalMonthMinutes +=
              liveMins > todayFirestoreMinutes ? liveMins : todayFirestoreMinutes;
        } else {
          totalMonthMinutes += todayFirestoreMinutes;
        }

        final int presentDays = presentDates.length;

        final int monthHours = totalMonthMinutes ~/ 60;
        final int monthMins = totalMonthMinutes % 60;
        final int unvHours = unverifiedAutoMinutes ~/ 60;
        final int unvMins = unverifiedAutoMinutes % 60;
        final String attendanceValue = '$presentDays/$totalWorkingDays';
        final String attendanceSubtitle = forgotCheckoutDays > 0
            ? '${monthHours}h ${monthMins}m verified • ${unvHours}h ${unvMins}m unverified ($forgotCheckoutDays review)'
            : '${monthHours}h ${monthMins}m Month Work';

        // Real-time EOD status for today
        if (_eodStream != null) {
          return StreamBuilder<QuerySnapshot>(
            stream: _eodStream,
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
    } else if (widget.isCheckedInOrOnBreak ||
        (widget.todayRecord != null && widget.todayRecord!.isWorking)) {
      eodValue = 'Working';
      eodSubtitle = 'Due by Checkout';
      eodIcon = Icons.edit_note_rounded;
    } else {
      eodValue = 'Pending';
      eodSubtitle = 'Action Required';
      eodIcon = Icons.description_outlined;
    }

    return Skeletonizer(
      enabled: widget.isAttendanceLoading,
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
