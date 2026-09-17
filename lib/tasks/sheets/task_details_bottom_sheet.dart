import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

void showTaskDetailsBottomSheet(
  BuildContext context,
  Map<String, dynamic> task,
) {
  final appColors = context.appColors;

  showModalBottomSheet(
    context: context,
    backgroundColor: appColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: appColors.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      task["title"] ?? "Untitled Task",
                      style: TextStyle(
                        color: appColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                task["project"] ?? "General",
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                task["description"] ?? "",
                style: TextStyle(
                  color: appColors.textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              _bottomDetail(
                Icons.person_outline_rounded,
                "Assigned By",
                task["assignedBy"] ?? "Admin",
                appColors,
              ),
              _bottomDetail(
                Icons.calendar_today_outlined,
                "Due Date",
                task["dueDate"] ?? "N/A",
                appColors,
              ),
              _bottomDetail(
                Icons.flag_outlined,
                "Priority",
                task["priority"] ?? "Low",
                appColors,
              ),
              _bottomDetail(
                Icons.timelapse_rounded,
                "Status",
                task["status"] ?? "Pending",
                appColors,
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "Close",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _bottomDetail(
  IconData icon,
  String title,
  String value,
  AppThemeColors appColors,
) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Icon(icon, color: appColors.textSecondary, size: 17),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            color: appColors.textSecondary,
            fontSize: 11,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: appColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
