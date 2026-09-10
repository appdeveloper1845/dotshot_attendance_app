import 'package:flutter/material.dart';
import '../calendar_attendance/calendar_attendance_page.dart';
import '../history/history_page.dart';

class TabBarScreen extends StatelessWidget {
  const TabBarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        appBar: AppBar(
          backgroundColor:
          theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,

          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(73),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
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

                // TabBar Container
                Padding(
                  padding:  EdgeInsets.fromLTRB(13, 12, 16, 12),
                  child: Container(
                    height: 50,
                    padding:  EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colorScheme.outline.withValues(alpha: 0.08),
                      ),
                    ),
                    child: TabBar(
                      physics: NeverScrollableScrollPhysics(),
                      dividerColor: Colors.transparent,
                      padding: EdgeInsets.zero,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicatorPadding: EdgeInsets.zero,
                      indicator: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.primary.withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      labelColor: colorScheme.onPrimary,
                      unselectedLabelColor: colorScheme.onSurfaceVariant,
                      labelStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1,
                      ),
                      splashBorderRadius: BorderRadius.circular(13),
                      tabAlignment: TabAlignment.fill,
                      tabs: const [
                        Tab(
                          text: 'Attendance',
                          iconMargin: EdgeInsets.only(bottom: 2),
                        ),
                        Tab(
                          text: 'History',
                          iconMargin: EdgeInsets.only(bottom: 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        body:  TabBarView(
            physics: NeverScrollableScrollPhysics(),
            children: [
              CalendarAttendancePage(),
              HistoryPage(),
            ],
        ),
      ),
    );
  }
}

