import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFF05070B);
  static const Color card = Color(0xFF0D1523);
  static const Color sheet = Color(0xFF10192B);
  static const Color input = Color(0xFF172437);

  static const Color border = Color(0xFF293B52);

  static const Color orange = Color(0xFFFF7414);
  static const Color orange2 = Color(0xFFFFA800);

  static const Color textPrimary = Color(0xFFF4F7FB);
  static const Color textSecondary = Color(0xFF91A0B5);
  static const Color label = Color(0xFFC8D1DE);
}

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  final List<Map<String, dynamic>> eodReports = [
    {
      'project': 'BIOMETRIC ATTENDANCE CORE',
      'date': '2026-09-01',
      'tasks': [
        'Built live face scanning reticle modal',
        'Implemented dark/light orange theme architecture',
      ],
      'blocker': 'None. Ready for sprint demo.',
      'tomorrow': 'Enhance monthly CSV export formatting.',
      'hours': '8.5 hrs',
    },
  ];
  // OPEN CREATE / EDIT EOD SHEET
  void _openEodBottomSheet({int? editIndex}) {
    final bool isEdit = editIndex != null;

    final Map<String, dynamic>? report =
    isEdit ? eodReports[editIndex!] : null;

    final TextEditingController projectController =
    TextEditingController(
      text: report?['project']?.toString() ?? '',
    );

    final TextEditingController blockerController =
    TextEditingController(
      text: report?['blocker']?.toString() ?? '',
    );

    final TextEditingController tomorrowController =
    TextEditingController(
      text: report?['tomorrow']?.toString() ?? '',
    );

    final List<TextEditingController> taskControllers = isEdit
        ? (report?['tasks'] as List<dynamic>)
        .map(
          (task) => TextEditingController(
        text: task.toString(),
      ),
    )
        .toList()
        : [
      TextEditingController(),
      TextEditingController(),
    ];

    if (taskControllers.isEmpty) {
      taskControllers.add(TextEditingController());
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.78),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.72,
                decoration: const BoxDecoration(
                  color: AppColors.sheet,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: Color(0xFF33465F),
                      width: 1,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 30,
                      offset: Offset(0, -10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // ==================================================
                    // HANDLE
                    // ==================================================

                    Container(
                      margin: const EdgeInsets.only(
                        top: 10,
                        bottom: 2,
                      ),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A4B62),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),

                    // ==================================================
                    // HEADER
                    // ==================================================

                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        18,
                        10,
                        14,
                        11,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.orange,
                                  AppColors.orange2,
                                ],
                              ),
                              borderRadius:
                              BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.description_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),

                          const SizedBox(width: 10),

                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEdit
                                      ? 'Edit EOD Report'
                                      : 'Create EOD Report',
                                  style: const TextStyle(
                                    color:
                                    AppColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isEdit
                                      ? 'Update your daily report'
                                      : 'Share your accomplishments for today',
                                  style: const TextStyle(
                                    color:
                                    AppColors.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // CLOSE
                          GestureDetector(
                            onTap: () {
                              Navigator.pop(sheetContext);
                            },
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color:
                                const Color(0xFF1B2A3F),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color:
                                  const Color(0xFF2B3D55),
                                ),
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Color(0xFF9AA8BA),
                                size: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Container(
                      height: 1,
                      color: const Color(0xFF202E42),
                    ),

                    // ==================================================
                    // BODY
                    // ==================================================

                    Expanded(
                      child: SingleChildScrollView(
                        physics:
                        const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          18,
                          15,
                          18,
                          20,
                        ),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            // PROJECT
                            _buildSectionTitle(
                              icon: Icons.work_outline,
                              title: 'Project',
                            ),

                            const SizedBox(height: 7),

                            _buildTextField(
                              controller:
                              projectController,
                              hintText:
                              'e.g. Biometric Attendance Architecture',
                              prefixIcon:
                              Icons.folder_open_outlined,
                            ),

                            const SizedBox(height: 16),

                            // ==================================================
                            // COMPLETED TASKS
                            // ==================================================

                            Row(
                              children: [
                                Expanded(
                                  child: _buildSectionTitle(
                                    icon:
                                    Icons.checklist_rounded,
                                    title:
                                    'Completed Tasks',
                                  ),
                                ),

                                GestureDetector(
                                  onTap: () {
                                    setSheetState(() {
                                      taskControllers.add(
                                        TextEditingController(),
                                      );
                                    });
                                  },
                                  child: Container(
                                    height: 29,
                                    padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 9,
                                    ),
                                    decoration:
                                    BoxDecoration(
                                      color:
                                      const Color(0xFF1E293A),
                                      borderRadius:
                                      BorderRadius.circular(
                                          9),
                                      border: Border.all(
                                        color:
                                        const Color(0xFF3A4A60),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize:
                                      MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.add,
                                          color:
                                          AppColors.orange,
                                          size: 15,
                                        ),
                                        SizedBox(width: 3),
                                        Text(
                                          'Add Task',
                                          style: TextStyle(
                                            color:
                                            Color(0xFFFF8A2A),
                                            fontSize: 10,
                                            fontWeight:
                                            FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 7),

                            // TASKS
                            ...List.generate(
                              taskControllers.length,
                                  (index) {
                                return _buildTaskField(
                                  controller:
                                  taskControllers[index],
                                  index: index,
                                  onDelete: () {
                                    if (taskControllers.length >
                                        1) {
                                      setSheetState(() {
                                        taskControllers[index]
                                            .dispose();

                                        taskControllers
                                            .removeAt(index);
                                      });
                                    }
                                  },
                                );
                              },
                            ),

                            const SizedBox(height: 9),

                            // BLOCKERS
                            _buildSectionTitle(
                              icon:
                              Icons.warning_amber_rounded,
                              title:
                              'Blockers / Roadblocks',
                            ),

                            const SizedBox(height: 7),

                            _buildTextField(
                              controller:
                              blockerController,
                              hintText:
                              'None or specify any impediments',
                              prefixIcon:
                              Icons.warning_amber_outlined,
                            ),

                            const SizedBox(height: 16),

                            // TOMORROW
                            _buildSectionTitle(
                              icon:
                              Icons.event_note_outlined,
                              title: 'Plan for Tomorrow',
                            ),

                            const SizedBox(height: 7),

                            _buildTextField(
                              controller:
                              tomorrowController,
                              hintText:
                              'e.g. Sprint demo & QA bug validation',
                              prefixIcon:
                              Icons.calendar_today_outlined,
                            ),

                            const SizedBox(height: 20),

                            // ==================================================
                            // SUBMIT BUTTON
                            // ==================================================

                            GestureDetector(
                              onTap: () {
                                _submitEodReport(
                                  sheetContext:
                                  sheetContext,
                                  projectController:
                                  projectController,
                                  taskControllers:
                                  taskControllers,
                                  blockerController:
                                  blockerController,
                                  tomorrowController:
                                  tomorrowController,
                                  editIndex: editIndex,
                                );
                              },
                              child: Container(
                                width: double.infinity,
                                height: 46,
                                decoration: BoxDecoration(
                                  gradient:
                                  const LinearGradient(
                                    begin:
                                    Alignment.centerLeft,
                                    end:
                                    Alignment.centerRight,
                                    colors: [
                                      AppColors.orange,
                                      AppColors.orange2,
                                    ],
                                  ),
                                  borderRadius:
                                  BorderRadius.circular(14),
                                  boxShadow: const [
                                    BoxShadow(
                                      color:
                                      Color(0x45FF7414),
                                      blurRadius: 15,
                                      offset:
                                      Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                  MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons
                                          .check_circle_outline,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      isEdit
                                          ? 'Update EOD Report'
                                          : 'Submit EOD Report',
                                      style:
                                      const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight:
                                        FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 9),

                            Center(
                              child: Text(
                                isEdit
                                    ? 'Your changes will be updated in Daily Reports'
                                    : 'Your report will be added to Daily Reports',
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
  // SECTION TITLE
  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
  }) {
    return Row(
      children: [
        Container(
          width: 23,
          height: 23,
          decoration: BoxDecoration(
            color: const Color(0xFF18263A),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            color: const Color(0xFFFF8A24),
            size: 13,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          title,
          style: const TextStyle(
            color: AppColors.label,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
  // TEXT FIELD
  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
  }) {
    return Container(
      height: 43,
      decoration: BoxDecoration(
        color: AppColors.input,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.next,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          prefixIcon: Icon(
            prefixIcon,
            color: const Color(0xFF74859B),
            size: 17,
          ),
          hintText: hintText,
          hintStyle: const TextStyle(
            color: Color(0xFF728197),
            fontSize: 11,
          ),
          contentPadding:
          const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 11,
          ),
        ),
      ),
    );
  }
  // TASK FIELD
  Widget _buildTaskField({
    required TextEditingController controller,
    required int index,
    required VoidCallback onDelete,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      height: 43,
      decoration: BoxDecoration(
        color: AppColors.input,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),

          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFF202F44),
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: Color(0xFF91A3B9),
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: TextField(
              controller: controller,
              textInputAction:
              TextInputAction.next,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: index == 0
                    ? 'e.g. Setup API endpoints'
                    : 'Enter completed task',
                hintStyle: const TextStyle(
                  color: Color(0xFF728197),
                  fontSize: 11,
                ),
              ),
            ),
          ),

          GestureDetector(
            onTap: onDelete,
            child: Container(
              width: 31,
              height: 31,
              margin:
              const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF211D28),
                borderRadius:
                BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFE16B76),
                size: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }
  // SUBMIT EOD
  void _submitEodReport({
    required BuildContext sheetContext,
    required TextEditingController projectController,
    required List<TextEditingController> taskControllers,
    required TextEditingController blockerController,
    required TextEditingController tomorrowController,
    int? editIndex,
  }) {
    final String project =
    projectController.text.trim();

    if (project.isEmpty) {
      _showMessage('Please enter project name');
      return;
    }

    final List<String> tasks = taskControllers
        .map(
          (controller) => controller.text.trim(),
    )
        .where(
          (task) => task.isNotEmpty,
    )
        .toList();

    if (tasks.isEmpty) {
      _showMessage(
        'Please add at least one completed task',
      );
      return;
    }

    final DateTime now = DateTime.now();

    final String date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final Map<String, dynamic> updatedReport = {
      'project': project.toUpperCase(),
      'date': editIndex != null
          ? eodReports[editIndex]['date']
          : date,
      'tasks': tasks,
      'blocker':
      blockerController.text.trim().isEmpty
          ? 'None'
          : blockerController.text.trim(),
      'tomorrow':
      tomorrowController.text.trim().isEmpty
          ? 'No plan added.'
          : tomorrowController.text.trim(),
      'hours': editIndex != null
          ? eodReports[editIndex]['hours']
          : '8.5 hrs',
    };

    setState(() {
      if (editIndex != null) {
        eodReports[editIndex] = updatedReport;
      } else {
        eodReports.insert(
          0,
          updatedReport,
        );
      }
    });

    Navigator.pop(sheetContext);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Text(
              editIndex != null
                  ? 'EOD Report updated successfully'
                  : 'EOD Report submitted successfully',
            ),
          ],
        ),
        backgroundColor:
        const Color(0xFF162A22),
        behavior:
        SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape:
        RoundedRectangleBorder(
          borderRadius:
          BorderRadius.circular(12),
        ),
      ),
    );
  }
  // MESSAGE
  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
        const Color(0xFF1B2638),
        behavior:
        SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape:
        RoundedRectangleBorder(
          borderRadius:
          BorderRadius.circular(12),
        ),
      ),
    );
  }
  // EOD CARD
  Widget _buildEodCard(
      Map<String, dynamic> report,
      int index,
      ) {
    final List<dynamic> tasks =
    report['tasks'];

    return Container(
      width: double.infinity,
      margin:
      const EdgeInsets.only(bottom: 14),
      padding:
      const EdgeInsets.fromLTRB(
        16,
        16,
        16,
        13,
      ),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius:
        BorderRadius.circular(15),
        border: Border.all(
          color: const Color(0xFF25364C),
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  report['project'],
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight:
                    FontWeight.w900,
                    letterSpacing: .3,
                  ),
                ),
              ),

              GestureDetector(
                onTap: () {
                  _openEodBottomSheet(
                    editIndex: index,
                  );
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(0xFF1B2A3F),
                    borderRadius:
                    BorderRadius.circular(9),
                    border: Border.all(
                      color:
                      const Color(0xFF33465F),
                    ),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color:
                    AppColors.orange,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          Text(
            report['date'],
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight:
              FontWeight.w700,
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'Accomplishments:',
            style: TextStyle(
              color: Color(0xFF8EA0B8),
              fontSize: 11,
              fontWeight:
              FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          ...tasks.map(
                (task) {
              return Padding(
                padding:
                const EdgeInsets.only(
                  bottom: 4,
                ),
                child: Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '• ',
                      style: TextStyle(
                        color:
                        AppColors.orange,
                        fontSize: 14,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        task.toString(),
                        style:
                        const TextStyle(
                          color:
                          Color(0xFFD7E0EC),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 7),

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            decoration:
            BoxDecoration(
              color:
              const Color(0xFF261A2B),
              borderRadius:
              BorderRadius.circular(11),
              border: Border.all(
                color:
                const Color(0xFF813348),
              ),
            ),
            child: RichText(
              text: TextSpan(
                children: [
                  const TextSpan(
                    text: 'Blocker: ',
                    style: TextStyle(
                      color:
                      Color(0xFFFF5475),
                      fontSize: 10,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text:
                    report['blocker'],
                    style:
                    const TextStyle(
                      color:
                      Color(0xFFFF9AAF),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Tomorrow: ',
                        style: TextStyle(
                          color:
                          Color(0xFF7F9BB9),
                          fontSize: 10,
                        ),
                      ),
                      TextSpan(
                        text:
                        report['tomorrow'],
                        style:
                        const TextStyle(
                          color:
                          Color(0xFF8DB0D4),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Text(
                report['hours'],
                style:
                const TextStyle(
                  color:
                  AppColors.orange,
                  fontSize: 10,
                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  // BUILD
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      AppColors.background,

      appBar: AppBar(
        backgroundColor:
        AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading:
        false,
        titleSpacing: 18,
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'Daily Reports',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),

            // ==================================================
            // FILE EOD BUTTON
            // ==================================================







            GestureDetector(
              onTap: () {
                _openEodBottomSheet();
              },
              child: Container(
                height: 34,
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 14,
                ),
                decoration:
                BoxDecoration(
                  gradient:
                  const LinearGradient(
                    colors: [
                      AppColors.orange,
                      AppColors.orange2,
                    ],
                  ),
                  borderRadius:
                  BorderRadius.circular(13),
                  boxShadow: const [
                    BoxShadow(
                      color:
                      Color(0x44FF7414),
                      blurRadius: 12,
                      offset:
                      Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize:
                  MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add,
                      color:
                      Colors.white,
                      size: 16,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'File EOD',
                      style: TextStyle(
                        color:
                        Colors.white,
                        fontSize: 10,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        bottom: const PreferredSize(
          preferredSize:
          Size.fromHeight(1.5),
          child: Divider(
            color:
            Color(0xFF202C3E),
            height: 1.5,
            thickness: 1.5,
          ),
        ),
      ),

      body: SafeArea(
        child: eodReports.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
          physics:
          const BouncingScrollPhysics(),
          padding:
          const EdgeInsets.fromLTRB(
            18,
            18,
            18,
            25,
          ),
          itemCount:
          eodReports.length,
          itemBuilder:
              (context, index) {
            return _buildEodCard(
              eodReports[index],
              index,
            );
          },
        ),
      ),
    );
  }
  // EMPTY STATE
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding:
        const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration:
              BoxDecoration(
                color:
                const Color(0xFF111D2E),
                borderRadius:
                BorderRadius.circular(20),
                border: Border.all(
                  color:
                  AppColors.border,
                ),
              ),
              child: const Icon(
                Icons
                    .description_outlined,
                color:
                AppColors.orange,
                size: 32,
              ),
            ),

            const SizedBox(height: 18),

            const Text(
              'No EOD Reports',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight:
                FontWeight.w800,
              ),
            ),

            const SizedBox(height: 7),

            const Text(
              'Create your first end-of-day report',
              textAlign:
              TextAlign.center,
              style: TextStyle(
                color:
                AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}