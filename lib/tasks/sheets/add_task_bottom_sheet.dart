import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/attendance_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';

void showAddTaskBottomSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: context.appColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => const _AddTaskSheet(),
  );
}

class _AddTaskSheet extends StatefulWidget {
  const _AddTaskSheet();

  @override
  State<_AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<_AddTaskSheet> {
  final _titleController = TextEditingController();
  final _projectController = TextEditingController(text: 'General');
  final _descController = TextEditingController();
  String _selectedPriority = 'Medium';
  bool _isLoading = false;

  @override
  void dispose() {
    _titleController.dispose();
    _projectController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submitTask() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a task title')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final now = DateTime.now();
      final dateFormatted =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      final empName = await AttendanceService.instance.resolveCurrentEmployeeName();

      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance.collection('tasks').add({
          'title': title,
          'project': _projectController.text.trim().isEmpty
              ? 'General'
              : _projectController.text.trim(),
          'description': _descController.text.trim(),
          'priority': _selectedPriority,
          'status': 'Pending',
          'isCompleted': false,
          'assignedTo': currentUserId ?? '',
          'assignedToUid': currentUserId ?? '',
          'assignedEmployeeId': empId,
          'assignedEmployeeName': empName,
          'userId': currentUserId ?? '',
          'assignedBy': 'Self',
          'assignedByName': empName,
          'assignedByUid': currentUserId ?? '',
          'dueDate': dateFormatted,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // Safe notification trigger only after successful Firestore write
      await NotificationService.instance.showTaskAddedNotification(taskTitle: title);

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('[AddTask] Error creating task: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add task: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 25,
      ),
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
          const SizedBox(height: 18),
          Text(
            'Add New Task',
            style: TextStyle(
              color: appColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _titleController,
            style: TextStyle(color: appColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Task Title',
              hintText: 'e.g. Complete attendance UI',
              hintStyle: TextStyle(color: appColors.textMuted, fontSize: 13),
              filled: true,
              fillColor: appColors.card2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: appColors.border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _projectController,
            style: TextStyle(color: appColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Project Name',
              hintText: 'General',
              filled: true,
              fillColor: appColors.card2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: appColors.border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descController,
            maxLines: 2,
            style: TextStyle(color: appColors.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Description (Optional)',
              filled: true,
              fillColor: appColors.card2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: appColors.border),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Priority: ',
                style: TextStyle(color: appColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(width: 8),
              for (final p in ['Low', 'Medium', 'High']) ...[
                ChoiceChip(
                  label: Text(
                    p,
                    style: TextStyle(
                      fontSize: 11,
                      color: _selectedPriority == p ? Colors.white : appColors.textSecondary,
                    ),
                  ),
                  selected: _selectedPriority == p,
                  selectedColor: AppColors.primary,
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedPriority = p);
                  },
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _submitTask,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Save Task',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
