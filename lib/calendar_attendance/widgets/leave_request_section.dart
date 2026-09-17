import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../models/day_attendance_info.dart';

class LeaveRequestSection extends StatelessWidget {
  final DateTime selectedMonth;
  final int? selectedDay;
  final String selectedLeaveType;
  final List<String> leaveTypes;
  final List<String> quickMessages;
  final TextEditingController reasonController;
  final FocusNode reasonFocusNode;
  final bool isSubmitting;
  final ValueChanged<String> onLeaveTypeChanged;
  final ValueChanged<String> onQuickMessageSelected;
  final VoidCallback onSubmit;

  const LeaveRequestSection({
    super.key,
    required this.selectedMonth,
    required this.selectedDay,
    required this.selectedLeaveType,
    required this.leaveTypes,
    required this.quickMessages,
    required this.reasonController,
    required this.reasonFocusNode,
    required this.isSubmitting,
    required this.onLeaveTypeChanged,
    required this.onQuickMessageSelected,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    final targetDayText = selectedDay != null
        ? '$selectedDay ${CalendarAttendanceUtils.getMonthName(selectedMonth)} ${selectedMonth.year}'
        : 'Select date';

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
          // Section Title & Selected Date Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Request Leave / Notice',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: appColors.textPrimary,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: appColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: appColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  targetDayText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: appColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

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
                backgroundColor:
                    isDark ? const Color(0xFF1B2333) : appColors.card2,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color:
                      isSelected ? appColors.primary : appColors.textSecondary,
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
          const SizedBox(height: 14),

          // Quick Message Template Chips
          Text(
            'Quick Message Templates',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: appColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ...quickMessages.map(
            (msg) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: () => onQuickMessageSelected(msg),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color:
                        isDark ? const Color(0xFF161E2E) : appColors.card2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark
                          ? Colors.transparent
                          : appColors.borderLight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 14,
                        color: appColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          msg,
                          style: TextStyle(
                            fontSize: 12,
                            color: appColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Free-form Message / Notice TextField
          TextField(
            controller: reasonController,
            focusNode: reasonFocusNode,
            maxLines: 3,
            style: TextStyle(color: appColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Write your leave message or reason here...',
              hintStyle: TextStyle(
                color: appColors.textMuted,
                fontSize: 13,
              ),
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
                borderSide:
                    BorderSide(color: appColors.primary, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Orange Submit Button matching Theme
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
                isSubmitting ? 'Submitting...' : 'Submit Leave Request',
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
