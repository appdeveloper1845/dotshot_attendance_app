import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import 'sheets/add_task_bottom_sheet.dart';
import 'sheets/task_details_bottom_sheet.dart';
import 'widgets/task_card.dart';
import 'widgets/task_empty_state.dart';
import 'widgets/task_filter_chip.dart';
import 'widgets/task_skeleton_list.dart';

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
  String selectedFilter = "All";
  String _employeeId = '';
  bool _isLoadingEmployee = true;

  @override
  void initState() {
    super.initState();
    _initEmployee();
  }

  Future<void> _initEmployee() async {
    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        _employeeId = empId;
        _isLoadingEmployee = false;
      });
    }
  }

  Filter? _buildTasksFilter(String? currentUserId) {
    if (currentUserId == null) return null;
    if (_employeeId.isNotEmpty && _employeeId != currentUserId) {
      return Filter.or(
        Filter('assignedTo', isEqualTo: currentUserId),
        Filter('assignedTo', isEqualTo: _employeeId),
        Filter('assignedEmployeeId', isEqualTo: _employeeId),
        Filter('assignedToUid', isEqualTo: currentUserId),
        Filter('userId', isEqualTo: currentUserId),
      );
    }
    return Filter.or(
      Filter('assignedTo', isEqualTo: currentUserId),
      Filter('assignedToUid', isEqualTo: currentUserId),
      Filter('userId', isEqualTo: currentUserId),
    );
  }

  Future<void> _onRefresh() async {
    try {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final filter = _buildTasksFilter(currentUserId);
      if (filter != null) {
        await FirebaseFirestore.instance
            .collection('tasks')
            .where(filter)
            .get(const GetOptions(source: Source.serverAndCache));
      }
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
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final tasksFilter = _buildTasksFilter(currentUserId);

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
            child: ListView(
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
          const SizedBox(height: 18),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _onRefresh,
              color: AppColors.primary,
              backgroundColor: theme.cardColor,
              child: (_isLoadingEmployee || tasksFilter == null)
                  ? const TaskSkeletonList()
                  : StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('tasks')
                          .where(tasksFilter)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const TaskSkeletonList();
                        }

                        if (snapshot.hasError) {
                          return LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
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

                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: const TaskEmptyState(),
                              ),
                            ),
                          );
                        }

                        // Map Firestore Documents to List
                        final allTasks = snapshot.data!.docs.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          data['id'] = doc.id;
                          return data;
                        }).toList();

                        // Sort by createdAt descending
                        allTasks.sort((a, b) {
                          final dynamic aCreated = a['createdAt'];
                          final dynamic bCreated = b['createdAt'];
                          DateTime? aTime;
                          DateTime? bTime;
                          if (aCreated is Timestamp) aTime = aCreated.toDate();
                          if (bCreated is Timestamp) bTime = bCreated.toDate();
                          if (aTime != null && bTime != null) {
                            return bTime.compareTo(aTime);
                          }
                          return 0;
                        });

                        // Apply Filter
                        final filteredTasks = selectedFilter == "All"
                            ? allTasks
                            : allTasks
                                .where((task) {
                                  final status = task["status"]?.toString().toLowerCase() ?? '';
                                  final target = selectedFilter.toLowerCase();
                                  if (target == 'pending') {
                                    return status == 'pending' || task['isCompleted'] == false;
                                  }
                                  if (target == 'completed') {
                                    return status == 'completed' || task['isCompleted'] == true;
                                  }
                                  return status == target;
                                })
                                .toList();

                        if (filteredTasks.isEmpty) {
                          return LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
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
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String title) {
    return TaskFilterChip(
      title: title,
      isSelected: selectedFilter == title,
      onTap: () {
        setState(() {
          selectedFilter = title;
        });
      },
    );
  }
}