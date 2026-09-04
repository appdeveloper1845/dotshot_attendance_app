import 'package:flutter/material.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  static const Color bg = Color(0xFF05070B);
  static const Color card = Color(0xFF0D1522);
  static const Color cardLight = Color(0xFF121C2B);
  static const Color border = Color(0xFF24344A);

  static const Color orange = Color(0xFFFF7A00);
  static const Color white = Color(0xFFF1F4F8);
  static const Color grey = Color(0xFF8999AF);

  String selectedFilter = "All";

  final List<Map<String, dynamic>> tasks = [
    {
      "title": "Complete Attendance Dashboard",
      "description":
      "Complete the dashboard UI and integrate attendance summary.",
      "project": "Biometric Attendance",
      "assignedBy": "Admin",
      "dueDate": "06 Sep 2026",
      "priority": "High",
    },
    {
      "title": "Implement CSV Export",
      "description":
      "Add monthly attendance CSV export functionality.",
      "project": "Attendance Core",
      "assignedBy": "Admin",
      "dueDate": "08 Sep 2026",
      "priority": "Medium",
    },
    {
      "title": "Improve Profile Screen",
      "description":
      "Improve profile UI, spacing and user information layout.",
      "project": "Attendance Application",
      "assignedBy": "Admin",
      "dueDate": "10 Sep 2026",
      "priority": "Low",
    },
    {
      "title": "Face Punch UI Integration",
      "description":
      "Integrate face scanner screen with attendance punch flow.",
      "project": "Biometric Attendance",
      "assignedBy": "Admin",
      "dueDate": "12 Sep 2026",
      "priority": "High",
    },
  ];

  @override
  Widget build(BuildContext context) {
    final filteredTasks = selectedFilter == "All"
        ? tasks
        : tasks.where(
          (task) => task["status"] == selectedFilter,
    ).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title:  Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Tasks",
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 3),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: Color(0xFF202C3E),
          ),
        ),
      ),

      body: Column(
        children: [
          SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip("All"),
                _filterChip("Pending"),
                _filterChip("In Progress"),
                _filterChip("Completed"),
              ],
            ),
          ),

          const SizedBox(height: 18),
          // TASK LIST
          Expanded(
            child: filteredTasks.isEmpty
                ? _emptyState()
                : ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                20,
                0,
                20,
                30,
              ),
              itemCount: filteredTasks.length,
              itemBuilder: (context, index) {
                return _taskCard(
                  filteredTasks[index],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // SUMMARY CARD

  Widget _summaryCard({
    required String value,
    required String label,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        height: 82,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: orange,
                ),
                const Spacer(),
                Text(
                  value,
                  style: const TextStyle(
                    color: white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

            const Spacer(),

            Text(
              label,
              style: const TextStyle(
                color: grey,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // FILTER CHIP

  Widget _filterChip(String title) {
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
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
        ),
        decoration: BoxDecoration(
          color: selected
              ? orange
              : const Color(0xFF101925),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? orange
                : border,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: selected
                ? Colors.black
                : grey,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // TASK CARD

  Widget _taskCard(Map<String, dynamic> task) {
    return GestureDetector(
      onTap: () {
        _showTaskDetails(task);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // TOP
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF18273A),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.assignment_outlined,
                    color: orange,
                    size: 20,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        task["title"],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        task["project"],
                        style: const TextStyle(
                          color: grey,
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

            // DESCRIPTION
            Text(
              task["description"],
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF9DAABD),
                fontSize: 11,
                height: 1.45,
              ),
            ),

            const SizedBox(height: 16),

            Container(
              height: 1,
              color: const Color(0xFF1D2A3B),
            ),

            const SizedBox(height: 14),

            // DETAILS
            Row(
              children: [

                Expanded(
                  child: _detail(
                    Icons.person_outline_rounded,
                    "Assigned by",
                    task["assignedBy"],
                  ),
                ),

                Expanded(
                  child: _detail(
                    Icons.calendar_today_outlined,
                    "Due date",
                    task["dueDate"],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),

            Row(
              children: [
                const Text(
                  "Status",
                  style: TextStyle(
                    color: grey,
                    fontSize: 10,
                  ),
                ),

                const SizedBox(width: 8),

              

                const Spacer(),

                const Text(
                  "View Details",
                  style: TextStyle(
                    color: orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(width: 5),

                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: orange,
                  size: 10,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // DETAIL

  Widget _detail(
      IconData icon,
      String title,
      String value,
      ) {
    return Row(
      children: [

        Icon(
          icon,
          color: grey,
          size: 14,
        ),

        const SizedBox(width: 7),

        Flexible(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [

              Text(
                title,
                style: const TextStyle(
                  color: grey,
                  fontSize: 8,
                ),
              ),

              const SizedBox(height: 3),

              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: white,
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

  // PRIORITY



  // STATUS

  Widget _statusChip(String status) {
    Color textColor;

    if (status == "Completed") {
      textColor = const Color(0xFF5ED39A);
    } else if (status == "In Progress") {
      textColor = const Color(0xFF65A9FF);
    } else {
      textColor = const Color(0xFFFFB454);
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: textColor.withOpacity(0.10),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: textColor,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // EMPTY

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [

          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: card,
              shape: BoxShape.circle,
              border: Border.all(
                color: border,
              ),
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: grey,
              size: 30,
            ),
          ),

          const SizedBox(height: 15),

          const Text(
            "No tasks found",
            style: TextStyle(
              color: white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          const Text(
            "No tasks available for this filter.",
            style: TextStyle(
              color: grey,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // TASK DETAILS

  void _showTaskDetails(
      Map<String, dynamic> task,
      ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              20,
              20,
              25,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [

                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius:
                      BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        task["title"],
                        style: const TextStyle(
                          color: white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Text(
                  task["project"],
                  style: const TextStyle(
                    color: orange,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 18),

                Text(
                  task["description"],
                  style: const TextStyle(
                    color: Color(0xFFADB9C9),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 20),

                _bottomDetail(
                  Icons.person_outline_rounded,
                  "Assigned By",
                  task["assignedBy"],
                ),

                _bottomDetail(
                  Icons.calendar_today_outlined,
                  "Due Date",
                  task["dueDate"],
                ),

                _bottomDetail(
                  Icons.flag_outlined,
                  "Priority",
                  task["priority"],
                ),

                _bottomDetail(
                  Icons.timelapse_rounded,
                  "Status",
                  task["status"],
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
                      backgroundColor: orange,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      "Update Status",
                      style: TextStyle(
                        fontSize: 12,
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
      ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [

          Icon(
            icon,
            color: grey,
            size: 17,
          ),

          const SizedBox(width: 10),

          Text(
            title,
            style: const TextStyle(
              color: grey,
              fontSize: 11,
            ),
          ),

          const Spacer(),

          Text(
            value,
            style:  TextStyle(
              color: white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // FILTER BOTTOM SHEET

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            20,
            20,
            25,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [

              const Text(
                "Filter Tasks",
                style: TextStyle(
                  color: white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 18),
            ],
          ),
        );
      },
    );
  }

}