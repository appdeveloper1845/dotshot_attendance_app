import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import 'controllers/tasks_controller.dart';
import 'sheets/add_task_bottom_sheet.dart';
import 'sheets/task_details_bottom_sheet.dart';
import 'widgets/task_card.dart';
import 'widgets/task_empty_state.dart';
import 'widgets/task_filter_chip.dart';
import 'widgets/task_skeleton_list.dart';

// Re-exports for backwards compatibility
export 'sheets/add_task_bottom_sheet.dart';
export 'sheets/task_details_bottom_sheet.dart';
export 'widgets/task_card.dart';
export 'widgets/task_empty_state.dart';
export 'widgets/task_filter_chip.dart';
export 'widgets/task_skeleton_list.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  late final TasksController _tasks;

  @override
  void initState() {
    super.initState();
    _tasks = Get.isRegistered<TasksController>()
        ? Get.find<TasksController>()
        : Get.put<TasksController>(TasksController());
    _tasks.initTasksSync();
  }

  Future<void> _onRefresh() async {
    try {
      await _tasks.initTasksSync(forceResubscribe: true);
    } catch (e) {
      debugPrint('Tasks refresh error: $e');
      if (mounted) {
        UIHelpers.showRefreshErrorSnackBar(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = context.appColors;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor:
            theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: Text(
          "Tasks",
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: IconButton(
              tooltip: 'Add Task',
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              onPressed: () => showAddTaskBottomSheet(context),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Divider(
            color: colorScheme.outline,
            height: 1.5,
            thickness: 1.5,
          ),
        ),
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: Obx(
              () => ListView(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                scrollDirection: Axis.horizontal,
                children: [
                  _buildChip("All"),
                  _buildChip("Pending"),
                  _buildChip("In Progress"),
                  _buildChip("Completed"),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _onRefresh,
              color: AppColors.primary,
              backgroundColor: theme.cardColor,
              child: Obx(() {
                if (_tasks.isLoadingEmployee.value ||
                    _tasks.isLoadingTasks.value) {
                  return const TaskSkeletonList();
                }

                if (_tasks.errorMessage.value != null) {
                  return LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 44,
                                color: AppColors.error.withValues(alpha: 0.7),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "Error fetching tasks",
                                style: TextStyle(
                                  color: appColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "Pull down to retry",
                                style: TextStyle(
                                  color: appColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final filteredTasks = _tasks.filteredTasks;
                if (filteredTasks.isEmpty) {
                  return LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: const TaskEmptyState(),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                  itemCount: filteredTasks.length,
                  itemBuilder: (context, index) {
                    final task = filteredTasks[index];
                    return TaskCard(
                      task: task,
                      onTap: () => showTaskDetailsBottomSheet(context, task),
                    );
                  },
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String title) {
    return TaskFilterChip(
      title: title,
      isSelected: _tasks.selectedFilter.value == title,
      onTap: () => _tasks.setFilter(title),
    );
  }
}
