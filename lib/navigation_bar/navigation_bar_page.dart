import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../daily_eod/daily_eod.dart';
import '../face_punch/face_punch_page.dart';
import '../profile/profile_page.dart';
import '../tab_bar/tab_bar.dart';
import '../tasks/tasks_page.dart';

class NavigationBarPage extends StatefulWidget {
  final int initialIndex;

  const NavigationBarPage({super.key, this.initialIndex = 0});

  /// Switch the active tab on the nearest [NavigationBarPage] in the widget tree.
  static void changeTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_NavigationBarPageState>();
    if (state != null) {
      state.setIndex(index);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => NavigationBarPage(initialIndex: index),
        ),
      );
    }
  }

  @override
  State<NavigationBarPage> createState() => _NavigationBarPageState();
}

class _NavigationBarPageState extends State<NavigationBarPage> {
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
  }

  void setIndex(int index) {
    if (currentIndex == index) return;
    setState(() {
      currentIndex = index;
    });
  }

  final List<Widget> pages = const [
    HomePage(),
    UpdatePage(),
    TasksPage(),
    TabBarScreen(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (currentIndex != 0) {
          setState(() {
            currentIndex = 0;
          });
          return;
        }
        await SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: IndexedStack(index: currentIndex, children: pages),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: appColors.navColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(23),
              topRight: Radius.circular(23),
            ),
            border: Border(
              top: BorderSide(color: appColors.navBorder, width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 15,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 72,
              child: Row(
                children: [
                  _buildNavItem(
                    index: 0,
                    icon: Icons.home_rounded,
                    label: 'Home',
                  ),
                  _buildNavItem(
                    index: 1,
                    icon: Icons.playlist_add_check_rounded,
                    label: 'Update',
                  ),
                  _buildNavItem(
                    index: 2,
                    icon: Icons.task_alt,
                    label: 'Tasks',
                  ),
                  _buildNavItem(
                    index: 3,
                    icon: Icons.calendar_month_rounded,
                    label: 'Attendance',
                  ),
                  _buildNavItem(
                    index: 4,
                    icon: Icons.person_rounded,
                    label: 'Profile',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool isSelected = currentIndex == index;
    final appColors = context.appColors;
    final isDark = context.isDark;
    final Color unselectedColor =
        isDark ? AppColors.unselectedColor : appColors.textMuted;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (currentIndex == index) return;
          setState(() {
            currentIndex = index;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: isSelected
                ? Border.all(
                    color: AppColors.primary.withValues(alpha: 0.20),
                    width: 1,
                  )
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  icon,
                  size: 23,
                  color: isSelected ? AppColors.primary : unselectedColor,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  color: isSelected ? AppColors.primary : unselectedColor,
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0.1,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
