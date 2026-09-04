import 'package:flutter/material.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  static const Color bg = Color(0xFF05070B);
  static const Color card = Color(0xFF0D131F);
  static const Color card2 = Color(0xFF111927);
  static const Color orange = Color(0xFFFF6500);
  static const Color white = Color(0xFFF5F7FA);
  static const Color grey = Color(0xFF8A95A8);
  static const Color border = Color(0xFF202C3E);
  static const Color green = Color(0xFF00E676);
  static const Color red = Color(0xFFFF5252);
  static const Color yellow = Color(0xFFFFB300);

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final List<Map<String, dynamic>> logs = const [
    {
      'date': '24 Jan 2026',
      'day': 'Friday',
      'inTime': '09:15 AM',
      'outTime': '06:30 PM',
      'totalHours': '9h 15m',
      'status': 'Present',
    },
    {
      'date': '23 Jan 2026',
      'day': 'Thursday',
      'inTime': '09:45 AM',
      'outTime': '06:30 PM',
      'totalHours': '8h 45m',
      'status': 'Late',
    },
    {
      'date': '22 Jan 2026',
      'day': 'Wednesday',
      'inTime': '09:10 AM',
      'outTime': '06:15 PM',
      'totalHours': '9h 05m',
      'status': 'Present',
    },
    {
      'date': '21 Jan 2026',
      'day': 'Tuesday',
      'inTime': '-- : --',
      'outTime': '-- : --',
      'totalHours': '0h 0m',
      'status': 'Leave',
    },
    {
      'date': '20 Jan 2026',
      'day': 'Monday',
      'inTime': '-- : --',
      'outTime': '-- : --',
      'totalHours': '0h 0m',
      'status': 'Absent',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HistoryPage.bg,
      appBar: AppBar(
        backgroundColor: HistoryPage.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 18,
        title: const Text(
          'Attendance History',
          style: TextStyle(
            color: HistoryPage.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        bottom:  PreferredSize(
          preferredSize: Size.fromHeight(1.5),
          child: Divider(
            color: Color(0xFF202C3E),
            height: 1.5,
            thickness: 1.5,
            indent: 0,
            endIndent: 0,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 12,),
            const Row(
              children: [
                Expanded(
                  child: _MonthlySummaryCard(
                    title: 'Present',
                    count: '20',
                    color: HistoryPage.green,
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: _MonthlySummaryCard(
                    title: 'Late',
                    count: '02',
                    color: HistoryPage.yellow,
                    icon: Icons.watch_later_outlined,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: _MonthlySummaryCard(
                    title: 'Absent',
                    count: '01',
                    color: HistoryPage.red,
                    icon: Icons.cancel_outlined,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: _MonthlySummaryCard(
                    title: 'Leave',
                    count: '01',
                    color: HistoryPage.grey,
                    icon: Icons.event_busy_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),
            const Text(
              'Daily Logs',
              style: TextStyle(
                color: HistoryPage.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),

            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: logs.length,
              separatorBuilder: (context, index) =>
              const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final log = logs[index];
                return _AttendanceTile(log: log);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TopButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _TopButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 43,
        width: 43,
        decoration: BoxDecoration(
          color: HistoryPage.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: HistoryPage.border),
        ),
        child: Icon(
          icon,
          color: HistoryPage.grey,
          size: 21,
        ),
      ),
    );
  }
}

class _MonthlySummaryCard extends StatelessWidget {
  final String title;
  final String count;
  final Color color;
  final IconData icon;

  const _MonthlySummaryCard({
    required this.title,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: HistoryPage.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HistoryPage.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          Text(
            count,
            style: const TextStyle(
              color: HistoryPage.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              color: HistoryPage.grey,
              fontSize: 9.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceTile extends StatelessWidget {
  final Map<String, dynamic> log;

  const _AttendanceTile({required this.log});

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Present':
        return HistoryPage.green;
      case 'Late':
        return HistoryPage.yellow;
      case 'Absent':
        return HistoryPage.red;
      default:
        return HistoryPage.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(log['status']);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HistoryPage.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HistoryPage.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    log['date'],
                    style: const TextStyle(
                      color: HistoryPage.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '•  ${log['day']}',
                    style: const TextStyle(
                      color: HistoryPage.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Text(
                  log['status'],
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Divider
          Container(
            height: 1,
            color: HistoryPage.border.withOpacity(0.5),
          ),
          const SizedBox(height: 14),

          // Time Logs & Total Hours Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _TimeColumn(
                label: 'CHECK IN',
                time: log['inTime'],
                icon: Icons.login_rounded,
              ),
              _TimeColumn(
                label: 'CHECK OUT',
                time: log['outTime'],
                icon: Icons.logout_rounded,
              ),
              _TimeColumn(
                label: 'TOTAL HRS',
                time: log['totalHours'],
                icon: Icons.timer_outlined,
                isHighlight: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeColumn extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;
  final bool isHighlight;

  const _TimeColumn({
    required this.label,
    required this.time,
    required this.icon,
    this.isHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 12,
              color: isHighlight ? HistoryPage.orange : HistoryPage.grey,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: HistoryPage.grey,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          time,
          style: TextStyle(
            color: isHighlight ? HistoryPage.orange : HistoryPage.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}