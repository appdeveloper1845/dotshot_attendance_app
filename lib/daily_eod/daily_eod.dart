import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/controllers/eod_controller.dart';
import '../core/theme/app_theme.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Service for user-specific EOD report operations and document ID generation.
class EodService {
  /// Generate a unique document ID based on User UID and EOD Date.
  /// Format: {uid}_{date} (e.g. USER123_2026-09-09)
  static String getDocId(String uid, String date) => '${uid}_$date';

  /// Fetch a specific user's EOD report for a given date.
  static Future<Map<String, dynamic>?> fetchUserEodByDate({
    required String uid,
    required String date,
  }) async {
    if (Firebase.apps.isEmpty) return null;
    final docId = getDocId(uid, date);
    final doc = await FirebaseFirestore.instance
        .collection('eod_reports')
        .doc(docId)
        .get();
    if (doc.exists && doc.data() != null) {
      final data = Map<String, dynamic>.from(doc.data()!);
      data['docId'] = doc.id;
      return data;
    }
    return null;
  }

  /// Real-time stream of a specific user's EOD report for a date.
  static Stream<DocumentSnapshot<Map<String, dynamic>>>? streamUserEodByDate({
    required String uid,
    required String date,
  }) {
    if (Firebase.apps.isEmpty) return null;
    final docId = getDocId(uid, date);
    return FirebaseFirestore.instance
        .collection('eod_reports')
        .doc(docId)
        .snapshots();
  }

  /// Real-time stream of all EOD reports for the logged-in user.
  static Stream<QuerySnapshot<Map<String, dynamic>>>? streamUserEodReports(
    String uid,
  ) {
    if (Firebase.apps.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('eod_reports')
        .where('userId', isEqualTo: uid)
        .snapshots();
  }
}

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

      final Map<String, dynamic> reportData = {
        'userId': uid ?? '',
        'uid': uid ?? '',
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
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (Firebase.apps.isNotEmpty) {
        final collection = FirebaseFirestore.instance.collection('eod_reports');
        // Store user-specific EOD with key: {uid}_{date}
        // Verify docId ownership so a user cannot overwrite another user's document
        final bool isCurrentUserDoc = uid != null &&
            widget.docId != null &&
            widget.docId!.startsWith('${uid}_');
        final String docId = isCurrentUserDoc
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

      // Update local EodController state for instantaneous UI sync and testing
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

      if (mounted) {
        Navigator.pop(context);
        _showSnackBar(
          _isEdit
              ? 'EOD Report updated successfully!'
              : 'EOD Report submitted successfully!',
          const Color(0xFF162A22),
        );
      }
    } catch (e) {
      _showSnackBar('Failed to save report: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color bgColor) {
    debugPrint('[EOD] $message');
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
            // DRAG HANDLE
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(20),
              ),
            ),

            // HEADER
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

            // FORM CONTENT
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // PROJECT FIELD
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

                    // COMPLETED TASKS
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

                    // TASK LIST
                    ...List.generate(
                      _taskControllers.length,
                      (index) => _buildTaskField(
                        controller: _taskControllers[index],
                        index: index,
                        onDelete: () => _removeTaskField(index),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // BLOCKERS FIELD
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
                              ? Skeletonizer(
                                  enabled: true,
                                  child: Text(
                                    _isEdit
                                        ? 'Updating Report...'
                                        : 'Submitting Report...',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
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
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: 7,
                ),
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

/// Firebase Real-time List View Page
class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  static final List<Map<String, dynamic>> _dummyReports = [
    {
      'date': 'Today',
      'projectName': 'DotShot Digital Attendance',
      'workingHours': '8h 30m',
      'completedTasks': [
        'Implemented biometric verification pipeline',
        'Updated UI components and navigation flow',
      ],
      'pendingTasks': ['Review unit tests'],
      'challenges': 'None',
    },
    {
      'date': 'Yesterday',
      'projectName': 'Employee Management Portal',
      'workingHours': '9h 00m',
      'completedTasks': [
        'Integrated Firestore sync and real-time streams',
      ],
      'pendingTasks': <String>[],
      'challenges': 'Network latency optimization',
    },
  ];

  Widget _buildSkeletonReports() {
    return Skeletonizer(
      enabled: true,
      child: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(13, 18, 18, 25),
        itemCount: _dummyReports.length,
        itemBuilder: (context, index) {
          return _buildEodCard(_dummyReports[index], 'dummy_$index', index);
        },
      ),
    );
  }
  // EOD CARD WIDGET
  Widget _buildEodCard(Map<String, dynamic> report, String docId, int index) {
    final List<dynamic> tasks = report['tasks'] is List ? report['tasks'] : [];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 13),
      decoration: BoxDecoration(
        color: context.appColors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.appColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  report['project']?.toString() ?? '',
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                  ),
                ),
              ),
              // EDIT BUTTON
              GestureDetector(
                onTap: () {
                  showEodBottomSheet(
                    context,
                    docId: docId,
                    initialData: report,
                  );
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: context.appColors.card2,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: context.appColors.border),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.orange,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            report['date']?.toString() ?? '',
            style: TextStyle(
              color: context.appColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Accomplishments:',
            style: TextStyle(
              color: context.appColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          ...tasks.map((task) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(
                      color: AppColors.orange,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      task.toString(),
                      style: TextStyle(
                        color: context.appColors.textPrimary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 7),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: context.isDark
                  ? const Color(0xFF261A2B)
                  : const Color(0xFFFFF0F3),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: context.isDark
                    ? const Color(0xFF813348)
                    : const Color(0xFFFFCCD5),
              ),
            ),
            child: RichText(
              text: TextSpan(
                children: [
                  const TextSpan(
                    text: 'remark: ',
                    style: TextStyle(
                      color: Color(0xFFFF5475),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: report['remark']?.toString() ?? 'None',
                    style: TextStyle(
                      color: context.isDark
                          ? const Color(0xFFFF9AAF)
                          : const Color(0xFFC0264A),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: 'Tomorrow: ',
                        style: TextStyle(
                          color: context.appColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                      TextSpan(
                        text: report['tomorrow']?.toString() ?? '',
                        style: TextStyle(
                          color: context.appColors.textPrimary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                report['hours']?.toString() ?? '',
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      EodController.instance.syncWithUser(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Theme.of(context).colorScheme.onSurface,
                  size: 19,
                ),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        titleSpacing: Navigator.canPop(context) ? 0 : 18,
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Daily Reports',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            GestureDetector(
              onTap: () {
                showEodBottomSheet(context);
              },
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.orange, AppColors.orange2],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44FF7414),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, color: Colors.white, size: 16),
                    SizedBox(width: 5),
                    Text(
                      'File EOD',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Divider(
            color: context.appColors.border,
            height: 1.5,
            thickness: 1.5,
          ),
        ),
      ),
      body: SafeArea(
        // If not logged in, show login prompt empty state
        child: (Firebase.apps.isNotEmpty && currentUserId == null)
            ? _buildEmptyState(
                title: 'Not Signed In',
                message: 'Please sign in to view your daily EOD reports',
              )
            : (Firebase.apps.isEmpty)
            ? ListenableBuilder(
                listenable: EodController.instance,
                builder: (context, _) {
                  final reports = EodController.instance.reports;
                  if (reports.isEmpty) {
                    return _buildEmptyState();
                  }
                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(13, 18, 18, 25),
                    itemCount: reports.length,
                    itemBuilder: (context, index) {
                      final reportData = reports[index];
                      final docId =
                          reportData['docId']?.toString() ?? 'offline_$index';
                      return _buildEodCard(reportData, docId, index);
                    },
                  );
                },
              )
            : StreamBuilder<QuerySnapshot>(
                // Fetch EOD reports strictly filtered by current user's UID
                stream: FirebaseFirestore.instance
                    .collection('eod_reports')
                    .where('userId', isEqualTo: currentUserId)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildSkeletonReports();
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Error loading reports: ${snapshot.error}',
                        style: TextStyle(
                          color: context.appColors.textSecondary,
                        ),
                      ),
                    );
                  }

                  final docs = List<QueryDocumentSnapshot>.from(
                    snapshot.data?.docs ?? [],
                  );

                  if (docs.isEmpty) {
                    return _buildEmptyState();
                  }

                  // Sort user reports: newest date first, then newest timestamp
                  docs.sort((a, b) {
                    final dataA = a.data() as Map<String, dynamic>;
                    final dataB = b.data() as Map<String, dynamic>;
                    final dateA = dataA['date']?.toString() ?? '';
                    final dateB = dataB['date']?.toString() ?? '';
                    final cmp = dateB.compareTo(dateA);
                    if (cmp != 0) return cmp;

                    final timeA =
                        (dataA['createdAt'] as Timestamp?)
                            ?.millisecondsSinceEpoch ??
                        (dataA['updatedAt'] as Timestamp?)
                            ?.millisecondsSinceEpoch ??
                        0;
                    final timeB =
                        (dataB['createdAt'] as Timestamp?)
                            ?.millisecondsSinceEpoch ??
                        (dataB['updatedAt'] as Timestamp?)
                            ?.millisecondsSinceEpoch ??
                        0;
                    return timeB.compareTo(timeA);
                  });

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(13, 18, 18, 25),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final reportData = doc.data() as Map<String, dynamic>;
                      return _buildEodCard(reportData, doc.id, index);
                    },
                  );
                },
              ),
      ),
    );
  }

  // EMPTY STATE
  Widget _buildEmptyState({String? title, String? message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: context.appColors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.appColors.border),
              ),
              child: const Icon(
                Icons.description_outlined,
                color: AppColors.orange,
                size: 32,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title ?? 'No EOD Reports',
              style: TextStyle(
                color: context.appColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message ?? 'Create your first end-of-day report',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.appColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
