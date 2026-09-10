import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class CalendarAttendancePage extends StatefulWidget {
  const CalendarAttendancePage({super.key});

  @override
  State<CalendarAttendancePage> createState() => _CalendarAttendancePageState();
}

class _CalendarAttendancePageState extends State<CalendarAttendancePage>
    with TickerProviderStateMixin {
  final TextEditingController _reasonController = TextEditingController();

  DateTime _selectedMonth = DateTime(2026, 9);
  int? _selectedDay = 8;

  late AnimationController _calendarController;

  final Map<String, Map<int, String>> _attendance = {
    '2026-9': {
      1: 'present',
      2: 'present',
      3: 'present',
      4: 'present',
      5: 'week_off',
      6: 'week_off',
      7: 'present',
      8: 'half_day',
      9: 'present',
      10: 'present',
      11: 'present',
      12: 'week_off',
      13: 'week_off',
      14: 'present',
      15: 'present',
      16: 'absent',
      17: 'present',
      18: 'present',
      19: 'week_off',
      20: 'week_off',
      21: 'present',
      22: 'present',
      23: 'present',
      24: 'present',
      25: 'present',
      26: 'week_off',
      27: 'week_off',
      28: 'present',
      29: 'present',
      30: 'absent',
    },
  };

  @override
  void initState() {
    super.initState();
    _calendarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _calendarController.forward();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _calendarController.dispose();
    super.dispose();
  }

  String get _monthKey => '${_selectedMonth.year}-${_selectedMonth.month}';

  Map<int, String> get _currentAttendance => _attendance[_monthKey] ?? {};

  Color _getStatusColor(String? status, AppThemeColors appColors) {
    switch (status) {
      case 'present':
        return appColors.green;
      case 'half_day':
        return appColors.yellow;
      case 'absent':
        return appColors.red;
      case 'week_off':
        return appColors.blue;
      default:
        return appColors.textMuted;
    }
  }

  String _getStatusName(String? status) {
    switch (status) {
      case 'present':
        return 'Present';
      case 'half_day':
        return 'Half Day';
      case 'absent':
        return 'Absent';
      case 'week_off':
        return 'Week Off';
      default:
        return 'No Record';
    }
  }

  IconData _getStatusIcon(String? status) {
    switch (status) {
      case 'present':
        return Icons.check_circle_rounded;
      case 'half_day':
        return Icons.timelapse_rounded;
      case 'absent':
        return Icons.cancel_rounded;
      case 'week_off':
        return Icons.weekend_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  int _daysInMonth(DateTime date) {
    return DateTime(date.year, date.month + 1, 0).day;
  }

  int _firstDayOffset(DateTime date) {
    return DateTime(date.year, date.month, 1).weekday - 1;
  }

  String _monthName() {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return months[_selectedMonth.month - 1];
  }

  int _countStatus(String status) {
    return _currentAttendance.values
        .where((element) => element == status)
        .length;
  }

  void _changeMonth(int value) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + value,
      );
      _selectedDay = null;
      _calendarController.reset();
      _calendarController.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatistics(appColors, isDark),
              const SizedBox(height: 18),
              _buildCalendar(appColors, isDark),
              const SizedBox(height: 18),
              _buildSelectedAttendance(appColors, isDark),
              const SizedBox(height: 18),
              _buildRequestSection(appColors, isDark),
            ],
          ),
        ),
      ),
    );
  }
  // STATISTICS BADGES (Top Row)
  Widget _buildStatistics(AppThemeColors appColors, bool isDark) {
    return Row(
      children: [
        _buildStatCard(
          'Present',
          _countStatus('present'),
          Icons.check_circle,
          appColors.green,
          appColors,
          isDark,
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          'Half Day',
          _countStatus('half_day'),
          Icons.access_time_filled,
          appColors.yellow,
          appColors,
          isDark,
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          'Absent',
          _countStatus('absent'),
          Icons.cancel,
          appColors.red,
          appColors,
          isDark,
        ),
        const SizedBox(width: 8),
        _buildStatCard(
          'Week Off',
          _countStatus('week_off'),
          Icons.weekend,
          appColors.blue,
          appColors,
          isDark,
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    int count,
    IconData icon,
    Color color,
    AppThemeColors appColors,
    bool isDark,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(16),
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
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: appColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: appColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
  // CALENDAR CARD
  Widget _buildCalendar(AppThemeColors appColors, bool isDark) {
    final days = _daysInMonth(_selectedMonth);
    final offset = _firstDayOffset(_selectedMonth);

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
          // Month Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_monthName()} ${_selectedMonth.year}',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: appColors.textPrimary,
                ),
              ),
              Row(
                children: [
                  _buildNavButton(
                    Icons.chevron_left_rounded,
                    () => _changeMonth(-1),
                    appColors,
                    isDark,
                  ),
                  const SizedBox(width: 6),
                  _buildNavButton(
                    Icons.chevron_right_rounded,
                    () => _changeMonth(1),
                    appColors,
                    isDark,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Week Headers
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .map(
                  (day) => SizedBox(
                    width: 32,
                    child: Text(
                      day,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: appColors.textMuted,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),

          // Grid Days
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
              return _buildDay(day, appColors, isDark);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavButton(
    IconData icon,
    VoidCallback onTap,
    AppThemeColors appColors,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1B2333) : appColors.card2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark
                ? Colors.transparent
                : appColors.borderLight,
          ),
        ),
        child: Icon(icon, size: 20, color: appColors.textPrimary),
      ),
    );
  }

  Widget _buildDay(int day, AppThemeColors appColors, bool isDark) {
    final status = _currentAttendance[day];
    final statusColor = _getStatusColor(status, appColors);
    final isSelected = _selectedDay == day;

    return GestureDetector(
      onTap: () => setState(() => _selectedDay = day),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected
              ? appColors.primary
              : status != null
                  ? statusColor.withValues(alpha: isDark ? 0.15 : 0.12)
                  : (isDark ? const Color(0xFF1B2333) : appColors.card2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? appColors.primary
                : status != null
                    ? statusColor.withValues(alpha: isDark ? 0.40 : 0.35)
                    : (isDark
                        ? Colors.transparent
                        : appColors.borderLight.withValues(alpha: 0.6)),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: appColors.primary.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            '$day',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected
                  ? Colors.white
                  : status != null
                      ? statusColor
                      : appColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
  // SELECTED DAY DETAILS
  Widget _buildSelectedAttendance(AppThemeColors appColors, bool isDark) {
    if (_selectedDay == null) return const SizedBox();

    final status = _currentAttendance[_selectedDay];
    final color = _getStatusColor(status, appColors);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.35 : 0.28),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.15 : 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_getStatusIcon(status), color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_selectedDay ${_monthName()} ${_selectedMonth.year}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: appColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _getStatusName(status),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestSection(AppThemeColors appColors, bool isDark) {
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
          Text(
            'Submit Request / Notice',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: appColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          // Text Field
          TextField(
            controller: _reasonController,
            maxLines: 3,
            style: TextStyle(color: appColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Yahan apna message likhein...',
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
                borderSide: BorderSide(color: appColors.primary, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Orange Submit Button matching Theme
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: () {
                if (_reasonController.text.trim().isNotEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Request submitted successfully!'),
                      backgroundColor: appColors.green,
                    ),
                  );
                  _reasonController.clear();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: appColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: const Text(
                'Submit Request',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

