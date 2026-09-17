import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../sheets/eod_bottom_sheet.dart';

class EodCard extends StatelessWidget {
  final Map<String, dynamic> report;
  final String docId;
  final int index;
  final VoidCallback? onEditTap;

  const EodCard({
    super.key,
    required this.report,
    required this.docId,
    required this.index,
    this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final List<dynamic> tasks = report['tasks'] is List ? report['tasks'] : [];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 13),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  report['project']?.toString() ?? '',
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                  ),
                ),
              ),
              // EDIT BUTTON
              GestureDetector(
                onTap: onEditTap ??
                    () {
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
          const SizedBox(height: 4),
          Text(
            report['date']?.toString() ?? '',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 7),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: context.isDark
                  ? const Color(0xFF261A2B)
                  : const Color(0xFFFFF0F3),
              borderRadius: BorderRadius.circular(11),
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
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: report['remark']?.toString() ?? 'None',
                    style: TextStyle(
                      color: context.isDark
                          ? const Color(0xFFFF9AAF)
                          : const Color(0xFFC0264A),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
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
                        text: report['tomorrow']?.toString() ?? '',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                report['hours']?.toString() ?? '',
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
