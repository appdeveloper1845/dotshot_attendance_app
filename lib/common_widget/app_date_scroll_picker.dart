import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';

/// Displays a bottom sheet wheel scroller date picker styled for DotShot Digital.
/// Returns the selected [DateTime] or null if cancelled.
Future<DateTime?> showAppDateScrollPicker(
  BuildContext context, {
  DateTime? initialDate,
  DateTime? minimumDate,
  DateTime? maximumDate,
  String title = 'Select Birthday',
  IconData titleIcon = Icons.cake_outlined,
  String? confirmButtonText,
}) async {
  final appColors = context.appColors;
  final isDark = context.isDark;

  final DateTime minDate = minimumDate ?? DateTime(1940, 1, 1);
  final DateTime maxDate = maximumDate ?? DateTime.now();

  // Sensible default for birthday: 24 years before maxDate (e.g. year 2002)
  final DateTime defaultInitial = DateTime(
    maxDate.year - 24,
    1,
    1,
  );

  DateTime selectedDate = initialDate ?? defaultInitial;
  if (selectedDate.isAfter(maxDate)) selectedDate = maxDate;
  if (selectedDate.isBefore(minDate)) selectedDate = minDate;

  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: appColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return _DateScrollPickerSheet(
        initialDate: selectedDate,
        minDate: minDate,
        maxDate: maxDate,
        title: title,
        titleIcon: titleIcon,
        confirmButtonText: confirmButtonText ??
            (title.toLowerCase().contains('birthday')
                ? 'Confirm Birthday'
                : 'Confirm Date'),
        isDark: isDark,
      );
    },
  );
}

class _DateScrollPickerSheet extends StatefulWidget {
  final DateTime initialDate;
  final DateTime minDate;
  final DateTime maxDate;
  final String title;
  final IconData titleIcon;
  final String confirmButtonText;
  final bool isDark;

  const _DateScrollPickerSheet({
    required this.initialDate,
    required this.minDate,
    required this.maxDate,
    required this.title,
    required this.titleIcon,
    required this.confirmButtonText,
    required this.isDark,
  });

  @override
  State<_DateScrollPickerSheet> createState() => _DateScrollPickerSheetState();
}

class _DateScrollPickerSheetState extends State<_DateScrollPickerSheet> {
  late DateTime _currentDate;

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _weekdays = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  @override
  void initState() {
    super.initState();
    _currentDate = widget.initialDate;
  }

  String _formatPreviewDate(DateTime date) {
    final weekday = _weekdays[date.weekday - 1];
    final day = date.day.toString().padLeft(2, '0');
    final month = _months[date.month - 1];
    final year = date.year.toString();
    return '$weekday, $day $month $year';
  }

  int _calculateAge(DateTime birthDate) {
    final today = DateTime.now();
    int age = today.year - birthDate.year;
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }
    return age > 0 ? age : 0;
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final int age = _calculateAge(_currentDate);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Grab Bar
            Center(
              child: Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: appColors.border,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Header: Title & Close Button
            Row(
              children: [
                Container(
                  height: 42,
                  width: 42,
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    widget.titleIcon,
                    color: AppColors.orange,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          color: appColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Scroll the wheels to select your date',
                        style: TextStyle(
                          color: appColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: appColors.textSecondary,
                    size: 22,
                  ),
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Cancel',
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Live Date Preview Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.orange.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.orange.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: AppColors.orange,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _formatPreviewDate(_currentDate),
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const Spacer(),
                  if (age > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.orange,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$age yrs',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Wheel Scroller (CupertinoDatePicker in custom theme)
            Container(
              height: 216,
              decoration: BoxDecoration(
                color: appColors.card2.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: appColors.border.withValues(alpha: 0.5),
                ),
              ),
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: widget.isDark ? Brightness.dark : Brightness.light,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: TextStyle(
                      color: appColors.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  dateOrder: DatePickerDateOrder.dmy,
                  initialDateTime: _currentDate,
                  minimumDate: widget.minDate,
                  maximumDate: widget.maxDate,
                  use24hFormat: true,
                  onDateTimeChanged: (DateTime newDate) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _currentDate = newDate;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Confirm Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  Navigator.pop(context, _currentDate);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  shadowColor: AppColors.orange.withValues(alpha: 0.3),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      widget.confirmButtonText,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
