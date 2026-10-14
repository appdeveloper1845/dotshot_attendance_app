import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';
import '../../services/notification_service.dart';
import '../services/eod_service.dart';

void showEodBottomSheet(
  BuildContext context, {
  String? docId,
  Map<String, dynamic>? initialData,
}) {
  showModalBottomSheet(
    useSafeArea: true,
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.78),
    builder: (sheetContext) =>
        EodBottomSheet(docId: docId, initialData: initialData),
  );
}

class EodBottomSheet extends StatefulWidget {
  final String? docId;
  final Map<String, dynamic>? initialData;

  const EodBottomSheet({super.key, this.docId, this.initialData});

  @override
  State<EodBottomSheet> createState() => _EodBottomSheetState();
}

class _EodBottomSheetState extends State<EodBottomSheet> {
  late final TextEditingController _projectController;
  late final TextEditingController _blockerController;
  late final TextEditingController _tomorrowController;
  final List<TextEditingController> _taskControllers = [];
  bool _isLoading = false;

  bool get _isEdit => widget.docId != null;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    _projectController = TextEditingController(text: data?['project'] ?? '');
    _blockerController = TextEditingController(text: data?['remark'] ?? '');
    _tomorrowController = TextEditingController(text: data?['tomorrow'] ?? '');
    if (data != null && data['tasks'] is List) {
      final List tasks = data['tasks'];
      for (var task in tasks) {
        _taskControllers.add(TextEditingController(text: task.toString()));
      }
    }
    if (_taskControllers.isEmpty) {
      _taskControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _projectController.dispose();
    _blockerController.dispose();
    _tomorrowController.dispose();
    for (final controller in _taskControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addTaskField() {
    setState(() {
      _taskControllers.add(TextEditingController());
    });
  }

  void _removeTaskField(int index) {
    if (_taskControllers.length > 1) {
      setState(() {
        final controller = _taskControllers.removeAt(index);
        controller.dispose();
      });
    }
  }

  Future<void> _submitEodReport() async {
    final String project = _projectController.text.trim();

    if (project.isEmpty) {
      _showSnackBar('Please enter a project name', const Color(0xFF11281E));
      return;
    }

    final List<String> tasks = _taskControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    if (tasks.isEmpty) {
      _showSnackBar('Please add at least one completed task', Colors.redAccent);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final DateTime now = DateTime.now();
      final String dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final String targetDate = widget.initialData?['date'] ?? dateStr;

      final User? currentUser = Firebase.apps.isNotEmpty
          ? FirebaseAuth.instance.currentUser
          : null;
      final String? uid = currentUser?.uid;

      if (Firebase.apps.isNotEmpty && uid == null) {
        _showSnackBar(
          'Please sign in to submit your EOD report',
          Colors.redAccent,
        );
        return;
      }

      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      final empName = await AttendanceService.instance.resolveCurrentEmployeeName();

      final Map<String, dynamic> reportData = {
        'userId': uid ?? '',
        'uid': uid ?? '',
        'employeeId': empId,
        'empId': empId,
        'employeeName': empName,
        'Username': empName,
        'name': empName,
        'project': project.toUpperCase(),
        'date': targetDate,
        'tasks': tasks,
        'remark': _blockerController.text.trim().isEmpty
            ? 'None'
            : _blockerController.text.trim(),
        'tomorrow': _tomorrowController.text.trim().isEmpty
            ? 'No plan added.'
            : _tomorrowController.text.trim(),
        'hours': widget.initialData?['hours'] ?? '8.5 hrs',
        'status': 'Submitted',
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (Firebase.apps.isNotEmpty) {
        final collection = FirebaseFirestore.instance.collection('eod_reports');
        final String docId = (_isEdit && widget.docId != null && widget.docId!.isNotEmpty)
            ? widget.docId!
            : (uid != null
                ? EodService.getDocId(uid, targetDate)
                : (widget.docId ?? collection.doc().id));

        if (!_isEdit && widget.docId == null) {
          reportData['createdAt'] = FieldValue.serverTimestamp();
        }

        await collection.doc(docId).set(reportData, SetOptions(merge: true));
        reportData['docId'] = docId;
      }

      if (_isEdit) {
        final reports = EodController.instance.reports;
        int targetIdx = -1;
        for (int i = 0; i < reports.length; i++) {
          if (reports[i]['docId'] == widget.docId ||
              reports[i]['date'] == targetDate) {
            targetIdx = i;
            break;
          }
        }
        if (targetIdx != -1) {
          EodController.instance.updateReport(targetIdx, reportData);
        } else {
          EodController.instance.addReport(reportData);
        }
      } else {
        EodController.instance.addReport(reportData);
      }

      // Safe notification trigger only after successful write
      if (_isEdit) {
        NotificationService.instance.showEodUpdatedNotification(
          project: project,
          dateStr: targetDate,
        );
      } else {
        NotificationService.instance.showEodSentNotification(
          project: project,
          dateStr: targetDate,
        );
      }

      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              _isEdit
                  ? 'EOD Report updated successfully!'
                  : 'EOD Report submitted successfully!',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            backgroundColor: const Color(0xFF162A22),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to save report: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color bgColor) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.84,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: context.isDark ? 0.55 : 0.15,
              ),
              blurRadius: 35,
              offset: const Offset(0, -10),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.orange, AppColors.orange2],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.orange.withValues(alpha: 0.25),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.description_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEdit ? 'Edit EOD Report' : 'Create EOD Report',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isEdit
                              ? 'Update your daily progress'
                              : 'Share your accomplishments for today',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // CLOSE
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.card2,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.border),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(height: 1, color: colors.border),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTitle(
                      icon: Icons.work_outline_rounded,
                      title: 'Project',
                      subtitle: 'Which project did you work on?',
                    ),
                    const SizedBox(height: 9),
                    _buildTextField(
                      controller: _projectController,
                      hintText: 'e.g. Biometric Attendance Architecture',
                      prefixIcon: Icons.folder_open_rounded,
                    ),
                    const SizedBox(height: 22),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildSectionTitle(
                            icon: Icons.checklist_rounded,
                            title: 'Completed Tasks',
                            subtitle: 'What did you complete today?',
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _addTaskField,
                          child: Container(
                            height: 34,
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            decoration: BoxDecoration(
                              color: AppColors.orange.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.orange.withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  color: AppColors.orange,
                                  size: 16,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Add Task',
                                  style: TextStyle(
                                    color: AppColors.orange,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(
                      _taskControllers.length,
                      (index) => _buildTaskField(
                        controller: _taskControllers[index],
                        index: index,
                        onDelete: () => _removeTaskField(index),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle(
                      icon: Icons.warning_amber_rounded,
                      title: 'Remark / Roadblocks',
                      subtitle: 'Anything blocking your progress?',
                    ),
                    const SizedBox(height: 9),
                    _buildTextField(
                      controller: _blockerController,
                      hintText: 'None or specify any impediments',
                      prefixIcon: Icons.warning_amber_outlined,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 22),
                    // TOMORROW PLAN FIELD
                    _buildSectionTitle(
                      icon: Icons.event_note_rounded,
                      title: 'Plan for Tomorrow',
                      subtitle: 'What are you planning next?',
                    ),
                    const SizedBox(height: 9),
                    _buildTextField(
                      controller: _tomorrowController,
                      hintText: 'e.g. Sprint demo & QA bug validation',
                      prefixIcon: Icons.calendar_today_outlined,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 25),
                    // SUBMIT BUTTON
                    GestureDetector(
                      onTap: _isLoading ? null : _submitEodReport,
                      child: Container(
                        width: double.infinity,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [AppColors.orange, AppColors.orange2],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.orange.withValues(alpha: 0.28),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Center(
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 9),
                                    Text(
                                      _isEdit
                                          ? 'Update EOD Report'
                                          : 'Submit EOD Report',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 11),
                    // FOOTER
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 11,
                          color: colors.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _isEdit
                              ? 'Your changes will be saved to Firebase'
                              : 'Your report will be synced to Firebase',
                          style: TextStyle(
                            color: colors.textMuted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
    String? subtitle,
  }) {
    final colors = context.appColors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.orange.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.orange.withValues(alpha: 0.18)),
          ),
          child: Icon(icon, color: AppColors.orange, size: 17),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    int maxLines = 1,
  }) {
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.card2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        style: TextStyle(
          color: colors.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        cursorColor: AppColors.orange,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: colors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(prefixIcon, color: AppColors.orange, size: 19),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 48,
            minHeight: 45,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildTaskField({
    required TextEditingController controller,
    required int index,
    required VoidCallback onDelete,
  }) {
    final colors = context.appColors;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: colors.card2,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: AppColors.orange,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              controller: controller,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              cursorColor: AppColors.orange,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'Enter completed task...',
                hintStyle: TextStyle(
                  color: colors.textMuted,
                  fontWeight: FontWeight.w500,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 5),
          GestureDetector(
            onTap: onDelete,
            child: Container(
              width: 31,
              height: 31,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
                size: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
