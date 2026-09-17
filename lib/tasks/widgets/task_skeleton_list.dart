import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'task_card.dart';

class TaskSkeletonList extends StatelessWidget {
  static final List<Map<String, dynamic>> dummyTasks = [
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

  const TaskSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      enabled: true,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
        itemCount: dummyTasks.length,
        itemBuilder: (context, index) {
          return TaskCard(task: dummyTasks[index]);
        },
      ),
    );
  }
}
