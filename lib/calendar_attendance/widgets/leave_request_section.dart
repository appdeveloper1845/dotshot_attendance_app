import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class LeaveRequestSection extends StatelessWidget {
  final List<DateTime> selectedDates;
  final String selectedLeaveType;
  final List<String> leaveTypes;
  final TextEditingController reasonController;
  final FocusNode reasonFocusNode;
  final bool isSubmitting;
  final ValueChanged<String> onLeaveTypeChanged;
  final ValueChanged<DateTime>? onRemoveDate;
  final VoidCallback? onClearAll;
  final VoidCallback onSubmit;

  const LeaveRequestSection({
    super.key,
    required this.selectedDates,
    required this.selectedLeaveType,
    required this.leaveTypes,
    required this.reasonController,
    required this.reasonFocusNode,
    required this.isSubmitting,
    required this.onLeaveTypeChanged,
    this.onRemoveDate,
    this.onClearAll,
    required this.onSubmit,
  });

  static const List<String> _shortWeekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _shortMonths = [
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

  String _formatChipDate(DateTime date) {
    final weekday = _shortWeekdays[date.weekday - 1];
    final month = _shortMonths[date.month - 1];
    return '$weekday, ${date.day} $month ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    final sortedDates = List<DateTime>.from(selectedDates)..sort();
    final count = sortedDates.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : appColors.border,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title & Total Days Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: appColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.event_note_rounded,
                      size: 18,
                      color: appColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Leave Request',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: appColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: appColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: appColors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      count == 0
                          ? '0 Days'
                          : 'Total: $count ${count == 1 ? "Day" : "Days"}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: appColors.primary,
                      ),
                    ),
                  ),
                  if (count > 0 && onClearAll != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: Icon(
                        Icons.clear_all_rounded,
                        size: 20,
                        color: appColors.textMuted,
                      ),
                      tooltip: 'Clear selection',
                      onPressed: onClearAll,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Selected Dates List / Chips
          Text(
            'Selected Dates ($count)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: appColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),

          if (count == 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1B2333) : appColors.card2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? Colors.transparent : appColors.borderLight,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.touch_app_rounded,
                    size: 18,
                    color: appColors.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tap dates on the calendar above to select them.',
                      style: TextStyle(
                        fontSize: 12,
                        color: appColors.textMuted,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: sortedDates.map((date) {
                return Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                  decoration: BoxDecoration(
                    color: appColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: appColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: appColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _formatChipDate(date),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: appColors.textPrimary,
                        ),
                      ),
                      if (onRemoveDate != null) ...[
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () => onRemoveDate!(date),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: appColors.primary.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 12,
                              color: appColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 16),

          // Leave Type Selector
          Text(
            'Leave Type',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: appColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: leaveTypes.map((type) {
              final isSelected = selectedLeaveType == type;
              return ChoiceChip(
                label: Text(type),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) {
                    onLeaveTypeChanged(type);
                  }
                },
                selectedColor: appColors.primary.withValues(alpha: 0.18),
                backgroundColor: isDark
                    ? const Color(0xFF1B2333)
                    : appColors.card2,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected
                      ? appColors.primary
                      : appColors.textSecondary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isSelected
                        ? appColors.primary
                        : (isDark ? Colors.transparent : appColors.borderLight),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Free-form Message / Reason TextField
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reason / Message',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: appColors.textMuted,
                ),
              ),
              Text(
                'Required',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: appColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: reasonController,
            focusNode: reasonFocusNode,
            maxLines: 3,
            style: TextStyle(color: appColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Enter your reason or message for leave...',
              hintStyle: TextStyle(color: appColors.textMuted, fontSize: 13),
              filled: true,
              fillColor: appColors.inputFill,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : appColors.borderLight,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: appColors.primary, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Submit Button matching Theme
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: isSubmitting ? null : onSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: appColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              icon: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                isSubmitting
                    ? 'Submitting...'
                    : count > 1
                        ? 'Submit Leave Request ($count Days)'
                        : 'Submit Leave Request',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
