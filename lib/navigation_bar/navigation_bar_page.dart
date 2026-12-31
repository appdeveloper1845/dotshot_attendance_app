import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../app/routes/app_routes.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../daily_eod/daily_eod.dart';
import '../face_punch/face_punch_page.dart';
import '../profile/profile_page.dart';
import '../tab_bar/tab_bar.dart';
import '../tasks/tasks_page.dart';
import 'controllers/navigation_controller.dart';

class NavigationBarPage extends StatefulWidget {
  final int initialIndex;

  const NavigationBarPage({super.key, this.initialIndex = 0});

  /// Switch the active tab via [NavigationController] or navigate to home shell.
  static void changeTab(BuildContext context, int index) {
    if (Get.isRegistered<NavigationController>()) {
      Get.find<NavigationController>().setIndex(index);
      return;
    }
    final state = context.findAncestorStateOfType<_NavigationBarPageState>();
    if (state != null) {
      state.setIndex(index);
    } else {
      Get.offAllNamed(AppRoutes.home, arguments: {'initialIndex': index});
    }
  }

  @override
  State<NavigationBarPage> createState() => _NavigationBarPageState();
}

class _NavigationBarPageState extends State<NavigationBarPage> {
  late final NavigationController _navController;

  @override
  void initState() {
    super.initState();
    _navController = Get.isRegistered<NavigationController>()
        ? Get.find<NavigationController>()
        : Get.put<NavigationController>(
            NavigationController(initialIndex: widget.initialIndex),
            permanent: false,
          );
    _navController.consumePendingTab();
  }

  void setIndex(int index) {
    _navController.setIndex(index);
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
        if (_navController.handleBackNavigation()) {
          return;
        }
        await SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Obx(
          () => IndexedStack(
            index: _navController.currentIndex.value,
            children: pages,
          ),
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: appColors.navColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
            border: Border(
              top: BorderSide(color: appColors.navBorder, width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.07),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 68,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final Color unselectedColor =
        isDark ? AppColors.unselectedColor : appColors.textMuted;

    return Expanded(
      child: Obx(() {
        final bool isSelected = _navController.currentIndex.value == index;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_navController.currentIndex.value == index) return;
            HapticFeedback.selectionClick();
            _navController.setIndex(index);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 2),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: isDark ? 0.14 : 0.10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: isSelected
                  ? Border.all(
                      color: AppColors.primary.withValues(alpha: 0.22),
                      width: 1,
                    )
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: isSelected ? 1.06 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    icon,
                    size: 22,
                    color: isSelected ? AppColors.primary : unselectedColor,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    color: isSelected ? AppColors.primary : unselectedColor,
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.1,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
