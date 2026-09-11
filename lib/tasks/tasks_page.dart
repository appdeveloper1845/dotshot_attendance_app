import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String selectedFilter = "All";

  static final List<Map<String, dynamic>> _dummyTasks = [
    {
      'title': 'Implement API Authentication',
      'priority': 'High',
      'status': 'In Progress',
      'progress': 0.65,
      'dueDate': 'Tomorrow',
    },
    {
      'title': 'Design User Profile Dashboard',
      'priority': 'Medium',
      'status': 'Todo',
      'progress': 0.30,
      'dueDate': 'Friday',
    },
    {
      'title': 'Write System Unit Tests',
      'priority': 'Low',
      'status': 'Completed',
      'progress': 1.0,
      'dueDate': 'Next Week',
    },
  ];

  Widget _buildSkeletonTasks(AppThemeColors appColors) {
    return Skeletonizer(
      enabled: true,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
        itemCount: _dummyTasks.length,
        itemBuilder: (context, index) {
          return _taskCard(_dummyTasks[index], appColors);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = context.appColors;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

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
                _filterChip("All", appColors),
                _filterChip("Pending", appColors),
                _filterChip("In Progress", appColors),
                _filterChip("Completed", appColors),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('tasks')
                  .where('assignedTo', isEqualTo: currentUserId) // User specific tasks
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _buildSkeletonTasks(appColors);
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      "Error fetching tasks",
                      style: TextStyle(color: appColors.textPrimary),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _emptyState(appColors);
                }

                // Map Firestore Documents to List
                final allTasks = snapshot.data!.docs.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  data['id'] = doc.id; // Optional: Document ID capture
                  return data;
                }).toList();

                // Apply Filter
                final filteredTasks = selectedFilter == "All"
                    ? allTasks
                    : allTasks
                    .where((task) => task["status"] == selectedFilter)
                    .toList();

                if (filteredTasks.isEmpty) {
                  return _emptyState(appColors);
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                  itemCount: filteredTasks.length,
                  itemBuilder: (context, index) {
                    return _taskCard(filteredTasks[index], appColors);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String title, AppThemeColors appColors) {
    final bool selected = selectedFilter == title;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedFilter = title;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : appColors.card2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : appColors.border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: selected ? Colors.white : appColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _taskCard(Map<String, dynamic> task, AppThemeColors appColors) {
    return GestureDetector(
      onTap: () {
        _showTaskDetails(task);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: appColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.assignment_outlined,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task["title"] ?? "Untitled Task",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: appColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        task["project"] ?? "General",
                        style: TextStyle(
                          color: appColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              task["description"] ?? "",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: appColors.textSecondary,
                fontSize: 11,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              height: 1,
              color: appColors.border,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _detail(
                    Icons.person_outline_rounded,
                    "Assigned by",
                    task["assignedBy"] ?? "Admin",
                    appColors,
                  ),
                ),
                Expanded(
                  child: _detail(
                    Icons.calendar_today_outlined,
                    "Due date",
                    task["dueDate"] ?? "N/A",
                    appColors,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Text(
                  "Status: ${task["status"] ?? "Pending"}",
                  style: TextStyle(
                    color: appColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                const Text(
                  "View Details",
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 5),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppColors.primary,
                  size: 10,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(
      IconData icon,
      String title,
      String value,
      AppThemeColors appColors,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          color: appColors.textSecondary,
          size: 14,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: appColors.textSecondary,
                  fontSize: 8,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: appColors.textPrimary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyState(AppThemeColors appColors) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: appColors.card,
              shape: BoxShape.circle,
              border: Border.all(color: appColors.border),
            ),
            child: Icon(
              Icons.task_alt_rounded,
              color: appColors.textSecondary,
              size: 30,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            "No tasks found",
            style: TextStyle(
              color: appColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            "No tasks assigned for this filter.",
            style: TextStyle(
              color: appColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  void _showTaskDetails(Map<String, dynamic> task) {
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
}