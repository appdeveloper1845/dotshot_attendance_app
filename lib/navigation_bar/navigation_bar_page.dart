import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../daily_eod/daily_eod.dart';
import '../face_punch/face_punch_page.dart';
import '../history/history_page.dart';
import '../profile/profile_page.dart';
import '../tasks/tasks_page.dart';

class NavigationBarPage extends StatefulWidget {
  const NavigationBarPage({super.key});

  @override
  State<NavigationBarPage> createState() => _NavigationBarPageState();
}

class _NavigationBarPageState extends State<NavigationBarPage> {
  int currentIndex = 0;

  final List<Widget> pages = [
    const HomePage(),
    const UpdatePage(),
    const TasksPage(),
    const HistoryPage(),
    const ProfilePage(),
  ];

  static const Color backgroundColor = Color(0xFF05070B);
  static const Color navColor = Color(0xFF0D131F);
  static const Color selectedColor = Color(0xFFFF6500);
  static const Color unselectedColor = Color(0xFF7F8A9D);
  static const Color borderColor = Color(0xFF202C3E);

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        if (currentIndex != 0) {
          setState(() {
            currentIndex = 0;
          });

          return false;
        }
        await SystemNavigator.pop();
        return false;
      },

      child: Scaffold(
        backgroundColor: backgroundColor,
        body: IndexedStack(index: currentIndex, children: pages),

        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: navColor,
            borderRadius: BorderRadius.circular(23),
            border: const Border(top: BorderSide(color: borderColor, width: 1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.35),
                blurRadius: 15,
                offset: Offset(0, -5),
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
                  _buildNavItem(index: 2, icon: Icons.task_alt, label: 'Tasks'),
                  _buildNavItem(
                    index: 3,
                    icon: Icons.calendar_month_rounded,
                    label: 'History',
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

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (currentIndex == index) {
            return;
          }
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
                ? selectedColor.withOpacity(0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: isSelected
                ? Border.all(color: selectedColor.withOpacity(0.20), width: 1)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.08 : 1.0,
                duration: Duration(milliseconds: 200),
                child: Icon(
                  icon,
                  size: 23,
                  color: isSelected ? selectedColor : unselectedColor,
                ),
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),

                style: TextStyle(
                  color: isSelected ? selectedColor : unselectedColor,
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
