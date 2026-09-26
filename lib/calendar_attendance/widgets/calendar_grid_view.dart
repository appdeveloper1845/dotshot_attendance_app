import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../models/day_attendance_info.dart';
import 'calendar_day_cell.dart';

class CalendarGridView extends StatelessWidget {
  final DateTime selectedMonth;
  final int? selectedDay;
  final Set<int>? selectedDays;
  final Map<int, DayAttendanceInfo> monthData;
  final ValueChanged<int> onDaySelected;
  final ValueChanged<int> onChangeMonth;
  final bool Function(int day)? isDaySelectable;
  final bool isLeaveMode;

  const CalendarGridView({
    super.key,
    required this.selectedMonth,
    this.selectedDay,
    this.selectedDays,
    required this.monthData,
    required this.onDaySelected,
    required this.onChangeMonth,
    this.isDaySelectable,
    this.isLeaveMode = false,
  });

  Set<int> get _effectiveSelectedDays =>
      selectedDays ?? (selectedDay == null ? <int>{} : {selectedDay!});

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final days = CalendarAttendanceUtils.getDaysInMonth(selectedMonth);
    final offset = CalendarAttendanceUtils.getFirstDayOffset(selectedMonth);
    final monthName = CalendarAttendanceUtils.getMonthName(selectedMonth);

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
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$monthName ${selectedMonth.year}',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: appColors.textPrimary,
                ),
              ),
              Row(
                children: [
                  _buildNavButton(
                    context: context,
                    icon: Icons.chevron_left_rounded,
                    onTap: () => onChangeMonth(-1),
                  ),
                  const SizedBox(width: 6),
                  _buildNavButton(
                    context: context,
                    icon: Icons.chevron_right_rounded,
                    onTap: () => onChangeMonth(1),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .asMap()
                .entries
                .map(
                  (entry) => SizedBox(
                    width: 32,
                    child: Text(
                      entry.value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: entry.key == 6
                            ? appColors.blue
                            : appColors.textMuted,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: offset + days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              if (index < offset) return const SizedBox();
              final day = index - offset + 1;
              final dayInfo = monthData[day];
              final selectable = isDaySelectable?.call(day) ?? true;
              final now = DateTime.now();
              final isCurrentMonth = selectedMonth.year == now.year &&
                  selectedMonth.month == now.month;
              final isToday = dayInfo?.isToday ??
                  (isCurrentMonth && day == now.day);
              return CalendarDayCell(
                day: day,
                info: dayInfo,
                isSelected: _effectiveSelectedDays.contains(day),
                isSelectable: selectable,
                isLeaveMode: isLeaveMode,
                isToday: isToday,
                onTap: () => onDaySelected(day),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavButton({
    required BuildContext context,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1B2333) : appColors.card2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? Colors.transparent : appColors.borderLight,
          ),
        ),
        child: Icon(icon, size: 20, color: appColors.textPrimary),
      ),
    );
  }
}
