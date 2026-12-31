import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../core/constants/app_colors.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../daily_eod/daily_eod.dart';
import '../../navigation_bar/navigation_bar_page.dart';

class PunchEodPreview extends StatefulWidget {
  const PunchEodPreview({super.key});

  @override
  State<PunchEodPreview> createState() => _PunchEodPreviewState();
}

class _PunchEodPreviewState extends State<PunchEodPreview> {
  Stream<QuerySnapshot>? _eodStream;
  String? _cachedUserId;

  void _ensureStream(String? currentUserId) {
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
    final colors = context.appColors;
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;
    _ensureStream(currentUserId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EOD REPORT',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Latest EOD Update',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: () {
                NavigationBarPage.changeTab(context, 1);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.orange.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View All',
                      style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 9,
                      color: AppColors.orange,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_eodStream != null)
          StreamBuilder<QuerySnapshot>(
            stream: _eodStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return _buildEodLoadingCard(context);
              }

              if (snapshot.hasError) {
                return _buildEodEmptyCard(context);
              }

              final docs = List<QueryDocumentSnapshot>.from(
                snapshot.data?.docs ?? [],
              );

              if (docs.isEmpty) {
                return _buildEodEmptyCard(context);
              }

              // Sort user reports: newest date first, then newest timestamp
              docs.sort((a, b) {
                final dataA = a.data() as Map<String, dynamic>;
                final dataB = b.data() as Map<String, dynamic>;
                final dateA = dataA['date']?.toString() ?? '';
                final dateB = dataB['date']?.toString() ?? '';
                final cmp = dateB.compareTo(dateA);
                if (cmp != 0) return cmp;

                final timeA =
                    (dataA['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                    (dataA['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                    0;
                final timeB =
                    (dataB['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                    (dataB['updatedAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                    0;
                return timeB.compareTo(timeA);
              });

              final latestDoc = docs.first;
              final reportData = latestDoc.data() as Map<String, dynamic>;
              return _buildEodCard(context, reportData, latestDoc.id);
            },
          )
        else
          ListenableBuilder(
            listenable: EodController.instance,
            builder: (context, _) {
              final latest = EodController.instance.latestReport;
              if (latest == null) {
                return _buildEodEmptyCard(context);
              }
              final docId = latest['docId']?.toString() ?? 'offline_latest';
              return _buildEodCard(context, latest, docId);
            },
          ),
      ],
    );
  }

  Widget _buildEodCard(
    BuildContext context,
    Map<String, dynamic> report,
    String docId,
  ) {
    final colors = context.appColors;
    final List tasks = (report['tasks'] is List) ? report['tasks'] : [];
    final String project = report['project']?.toString() ?? 'Daily Report';
    final String dateStr = report['date']?.toString() ?? 'Today';
    final String remarkText = report['remark']?.toString() ?? 'None';
    final String tomorrowText =
        report['tomorrow']?.toString() ?? 'No plan added';
    final String hoursText = report['hours']?.toString() ?? '';

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 250),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.20 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  project,
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () {
                  showEodBottomSheet(
                    context,
                    docId: docId,
                    initialData: report,
                  );
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors.card2,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: colors.border),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.orange,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            dateStr,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Flexible(
            child: RawScrollbar(
              thumbColor: AppColors.orange.withValues(alpha: 0.35),
              radius: const Radius.circular(8),
              thickness: 3,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (tasks.isNotEmpty) ...[
                      Text(
                        'Accomplishments:',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ...tasks.map((task) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: AppColors.orange,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  task.toString(),
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 6),
                    ],
                    if (remarkText != 'None' && remarkText.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: context.isDark
                              ? const Color(0xFF261A2B)
                              : const Color(0xFFFFF0F3),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: context.isDark
                                ? const Color(0xFF813348)
                                : const Color(0xFFFFCCD5),
                          ),
                        ),
                        child: RichText(
                          text: TextSpan(
                            children: [
                              const TextSpan(
                                text: 'remark: ',
                                style: TextStyle(
                                  color: Color(0xFFFF5475),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: remarkText,
                                style: TextStyle(
                                  color: context.isDark
                                      ? const Color(0xFFFF9AAF)
                                      : const Color(0xFFC0264A),
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Tomorrow: ',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                                TextSpan(
                                  text: tomorrowText,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (hoursText.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            hoursText,
                            style: const TextStyle(
                              color: AppColors.orange,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEodEmptyCard(BuildContext context) {
    final colors = context.appColors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.20 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.edit_note_rounded, color: AppColors.orange),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No EOD Update',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Submit your daily update to see it here.',
                  style: TextStyle(color: colors.textSecondary, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => showEodBottomSheet(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.orange, AppColors.orange2],
                ),
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33FF7414),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Text(
                'File EOD',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEodLoadingCard(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.appColors.card,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: context.appColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Daily Work Summary',
                  style: TextStyle(
                    color: context.appColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Loading...',
                    style: TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Fetching latest user task and EOD progress updates...',
              style: TextStyle(
                color: context.appColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
