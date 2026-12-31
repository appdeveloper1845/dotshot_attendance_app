import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../controllers/late_arrival_controller.dart';
import '../models/late_arrival_notice.dart';
import 'status_chip.dart';

/// Compact, theme-aware card rendered ONLY inside `CalendarAttendancePage`
/// allowing an employee to notify the admin once per IST calendar month when
/// arriving late today.
class LateArrivalMessageCard extends StatelessWidget {
  final LateArrivalController controller;

  const LateArrivalMessageCard({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Obx(() {
      final isLoading = controller.isLoading.value;
      final isSubmitting = controller.isSubmitting.value;
      final notice = controller.currentMonthNotice.value;
      final error = controller.errorMessage.value;
      final dateKey = controller.todayIstDateKey.value;
      final displayDate = dateKey.isNotEmpty
          ? LateArrivalIstUtils.formatDateKeyDisplay(dateKey)
          : '';

      return Container(
        key: const Key('late_arrival_message_card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _borderColor(notice, appColors, isDark),
            width: 1.2,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              context: context,
              displayDate: displayDate,
              notice: notice,
            ),
            const SizedBox(height: 12),
            Divider(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            if (isLoading)
              _buildLoadingState(context)
            else if (notice != null)
              _buildSubmittedState(context, notice)
            else
              _buildFormState(
                context: context,
                isSubmitting: isSubmitting,
                error: error,
              ),
          ],
        ),
      );
    });
  }

  Color _borderColor(
    LateArrivalNotice? notice,
    AppThemeColors appColors,
    bool isDark,
  ) {
    if (notice == null) {
      return isDark ? Colors.white.withValues(alpha: 0.06) : appColors.border;
    }
    if (notice.isApproved) {
      return appColors.green.withValues(alpha: isDark ? 0.40 : 0.32);
    }
    if (notice.isRejected) {
      return appColors.red.withValues(alpha: isDark ? 0.40 : 0.32);
    }
    return appColors.yellow.withValues(alpha: isDark ? 0.40 : 0.32);
  }

  Widget _buildHeader({
    required BuildContext context,
    required String displayDate,
    required LateArrivalNotice? notice,
  }) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.schedule_send_rounded,
            size: 20,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Late Arrival Message',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                  ),
                  if (notice != null) StatusChip(status: notice.status),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'Are you going to arrive late today? Inform your admin in advance.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: appColors.textSecondary,
                  height: 1.3,
                ),
              ),
              if (displayDate.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  key: const Key('late_arrival_today_chip'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: appColors.primary
                        .withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: appColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_clock_rounded,
                        size: 12.5,
                        color: appColors.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Today • $displayDate (IST)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: appColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    final appColors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: appColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Checking monthly status...',
            style: TextStyle(
              fontSize: 12,
              color: appColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormState({
    required BuildContext context,
    required bool isSubmitting,
    required String? error,
  }) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final charCount = controller.characterCount;
    final nonWsCount = controller.nonWhitespaceCount;
    final bool tooShort = charCount > 0 &&
        nonWsCount < LateArrivalNotice.minNonWhitespaceChars;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('late_arrival_message_input'),
          controller: controller.messageController,
          enabled: !isSubmitting,
          minLines: 3,
          maxLines: 5,
          maxLength: LateArrivalNotice.maxMessageChars,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(
            fontSize: 13,
            color: appColors.textPrimary,
            height: 1.4,
          ),
          decoration: InputDecoration(
            hintText:
                'Write a message explaining why you are arriving late today...',
            hintStyle: TextStyle(
              fontSize: 12.5,
              color: appColors.textMuted,
            ),
            filled: true,
            fillColor: appColors.inputFill,
            counterText: '',
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: appColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: appColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.4,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: appColors.border.withValues(alpha: 0.5),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                tooShort
                    ? 'Minimum ${LateArrivalNotice.minNonWhitespaceChars} characters required.'
                    : 'One message allowed per calendar month (IST).',
                style: TextStyle(
                  fontSize: 10.5,
                  color: tooShort ? appColors.yellow : appColors.textMuted,
                  fontWeight: tooShort ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
            Text(
              '$charCount/${LateArrivalNotice.maxMessageChars}',
              key: const Key('late_arrival_char_counter'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: charCount >= LateArrivalNotice.maxMessageChars
                    ? appColors.red
                    : appColors.textMuted,
              ),
            ),
          ],
        ),
        if (error != null && error.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('late_arrival_error_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: appColors.red.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: appColors.red.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: appColors.red,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    error,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: appColors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton(
            key: const Key('late_arrival_notify_button'),
            onPressed: isSubmitting ? null : () => controller.submitMessage(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor:
                  AppColors.primary.withValues(alpha: isSubmitting ? 0.65 : 0.35),
              disabledForegroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: isSubmitting
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Sending...',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        error != null
                            ? Icons.refresh_rounded
                            : Icons.send_rounded,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        error != null ? 'Retry Notify Admin' : 'Notify Admin',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmittedState(BuildContext context, LateArrivalNotice notice) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    final Color accentColor;
    final IconData statusIcon;
    final String statusBannerText;

    if (notice.isApproved) {
      accentColor = appColors.green;
      statusIcon = Icons.check_circle_rounded;
      statusBannerText =
          'Your late arrival request has been approved by the admin.';
    } else if (notice.isRejected) {
      accentColor = appColors.red;
      statusIcon = Icons.cancel_rounded;
      statusBannerText =
          'Your late arrival request has been rejected by the admin.';
    } else {
      accentColor = appColors.yellow;
      statusIcon = Icons.hourglass_top_rounded;
      statusBannerText =
          'Your late arrival request has been sent to the admin and is waiting for approval.';
    }

    final formattedDate =
        LateArrivalIstUtils.formatDateKeyDisplay(notice.dateKey);
    final formattedSubmittedAt = notice.submittedAt != null
        ? LateArrivalIstUtils.formatIstDateTime(notice.submittedAt!)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          key: const Key('late_arrival_status_banner'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.30),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(statusIcon, size: 18, color: accentColor),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  statusBannerText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : appColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? appColors.card2 : appColors.inputFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: appColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Submitted Message',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: appColors.textMuted,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                notice.message,
                key: const Key('late_arrival_submitted_message'),
                style: TextStyle(
                  fontSize: 12.5,
                  color: appColors.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 12,
                        color: appColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        formattedDate,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: appColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  if (formattedSubmittedAt != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: appColors.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          formattedSubmittedAt,
                          key: const Key('late_arrival_submitted_time'),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: appColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        if (notice.hasAdminResponse) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('late_arrival_admin_response'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: isDark ? 0.10 : 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accentColor.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notice.isRejected ? 'Rejection Reason' : 'Admin Response',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  notice.adminResponse!,
                  style: TextStyle(
                    fontSize: 12,
                    color: appColors.textPrimary,
                    height: 1.35,
                  ),
                ),
                if (notice.reviewedAt != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Reviewed: ${LateArrivalIstUtils.formatIstDateTime(notice.reviewedAt!)}',
                    style: TextStyle(
                      fontSize: 10,
                      color: appColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 13.5,
              color: appColors.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Monthly quota used (${notice.monthKey} IST). Only one submission is allowed per month.',
                style: TextStyle(
                  fontSize: 10.5,
                  color: appColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
