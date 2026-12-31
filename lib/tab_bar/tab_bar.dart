import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../calendar_attendance/calendar_attendance_page.dart';
import '../history/history_page.dart';

class TabBarScreen extends StatefulWidget {
  const TabBarScreen({super.key});

  @override
  State<TabBarScreen> createState() => _TabBarScreenState();
}

class _TabBarScreenState extends State<TabBarScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (_tabController.index == index) return;
    HapticFeedback.selectionClick();
    _tabController.animateTo(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final headerBackgroundColor =
        theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        backgroundColor: headerBackgroundColor,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        toolbarHeight: 0,
      ),
      body: Column(
        children: [
          ColoredBox(
            color: headerBackgroundColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Text(
                    'Attendance',
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Visible Divider
                Divider(
                  color: colorScheme.outline,
                  height: 1.5,
                  thickness: 1.5,
                  indent: 0,
                  endIndent: 0,
                ),

                // Animated TabBar Container
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Container(
                    height: 50,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colorScheme.outline.withValues(alpha: 0.08),
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final tabWidth = constraints.maxWidth / 2;
                        return AnimatedBuilder(
                          animation: _tabController.animation!,
                          builder: (context, child) {
                            final animValue = _tabController.animation!.value;
                            return Stack(
                              children: [
                                // Smooth sliding pill indicator
                                Positioned(
                                  left: animValue * tabWidth,
                                  top: 0,
                                  bottom: 0,
                                  width: tabWidth,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary,
                                      borderRadius: BorderRadius.circular(13),
                                      boxShadow: [
                                        BoxShadow(
                                          color: colorScheme.primary
                                              .withValues(alpha: 0.28),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                // Interactive animated tab buttons
                                Row(
                                  children: [
                                    _AnimatedTabButton(
                                      index: 0,
                                      title: 'Attendance',
                                      icon: Icons.calendar_month_rounded,
                                      progress:
                                          (1.0 - animValue).clamp(0.0, 1.0),
                                      colorScheme: colorScheme,
                                      onTap: () => _onTabTapped(0),
                                    ),
                                    _AnimatedTabButton(
                                      index: 1,
                                      title: 'History',
                                      icon: Icons.history_rounded,
                                      progress: animValue.clamp(0.0, 1.0),
                                      colorScheme: colorScheme,
                                      onTap: () => _onTabTapped(1),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: const [CalendarAttendancePage(), HistoryPage()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedTabButton extends StatefulWidget {
  final int index;
  final String title;
  final IconData icon;
  final double progress;
  final ColorScheme colorScheme;
  final VoidCallback onTap;

  const _AnimatedTabButton({
    required this.index,
    required this.title,
    required this.icon,
    required this.progress,
    required this.colorScheme,
    required this.onTap,
  });

  @override
  State<_AnimatedTabButton> createState() => _AnimatedTabButtonState();
}

class _AnimatedTabButtonState extends State<_AnimatedTabButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final textColor = Color.lerp(
      widget.colorScheme.onSurfaceVariant,
      widget.colorScheme.onPrimary,
      widget.progress,
    )!;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) {
          setState(() => _isPressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _isPressed = false),
        child: Center(
          child: AnimatedScale(
            scale: _isPressed ? 0.94 : (1.0 + (0.04 * widget.progress)),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.icon,
                  size: 16,
                  color: textColor,
                ),
                const SizedBox(width: 6),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: widget.progress > 0.5
                        ? FontWeight.w700
                        : FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
