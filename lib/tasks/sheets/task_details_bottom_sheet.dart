import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../controllers/tasks_controller.dart';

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
      return _TaskDetailsSheet(task: task);
    },
  );
}

class _TaskDetailsSheet extends StatefulWidget {
  final Map<String, dynamic> task;

  const _TaskDetailsSheet({required this.task});

  @override
  State<_TaskDetailsSheet> createState() => _TaskDetailsSheetState();
}

class _TaskDetailsSheetState extends State<_TaskDetailsSheet> {
  late String _currentStatus;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.task['status']?.toString() ?? 'Pending';
  }

  Future<void> _updateStatus(String newStatus) async {
    if (newStatus == _currentStatus || _isUpdating) return;

    final taskTitle = widget.task['title']?.toString() ?? 'Untitled Task';
    final tasksController = Get.isRegistered<TasksController>()
        ? Get.find<TasksController>()
        : Get.put<TasksController>(TasksController());

    setState(() {
      _isUpdating = true;
    });

    try {
      final result = await tasksController.updateTaskStatus(
        task: widget.task,
        newStatus: newStatus,
      );

      if (!result.success) {
        if (mounted) {
          setState(() => _isUpdating = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.errorMessage ?? 'Failed to update status'),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }

      await NotificationService.instance.showTaskUpdatedNotification(
        taskTitle: taskTitle,
        status: newStatus,
      );

      if (mounted) {
        setState(() {
          _currentStatus = newStatus;
          _isUpdating = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Task status updated to "$newStatus"'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUpdating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final task = widget.task;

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
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  Icon(Icons.timelapse_rounded,
                      color: appColors.textSecondary, size: 17),
                  const SizedBox(width: 10),
                  Text(
                    "Status",
                    style: TextStyle(
                      color: appColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    initialValue: _currentStatus,
                    enabled: !_isUpdating,
                    onSelected: _updateStatus,
                    color: appColors.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: appColors.border),
                    ),
                    itemBuilder: (context) => [
                      _statusMenuItem('Pending', appColors),
                      _statusMenuItem('In Progress', appColors),
                      _statusMenuItem('Completed', appColors),
                    ],
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isUpdating)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          Text(
                            _currentStatus,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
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
  }

  PopupMenuItem<String> _statusMenuItem(
      String status, AppThemeColors appColors) {
    final isSelected = status == _currentStatus;
    return PopupMenuItem<String>(
      value: status,
      child: Row(
        children: [
          Icon(
            isSelected
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: isSelected ? AppColors.primary : appColors.textMuted,
          ),
          const SizedBox(width: 8),
          Text(
            status,
            style: TextStyle(
              color: isSelected ? AppColors.primary : appColors.textPrimary,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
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
}

