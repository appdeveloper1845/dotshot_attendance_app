import 'package:flutter/material.dart';
import 'daily_eod/daily_eod.dart';

class AppColors {
  static const Color background = Color(0xFF05070B);
  static const Color card = Color(0xFF101827);
  static const Color darkCard = Color(0xFF050B18);
  static const Color border = Color(0xFF26344A);

  static const Color orange = Color(0xFFFF7414);
  static const Color orange2 = Color(0xFFFFA800);

  static const Color white = Color(0xFFF5F7FB);
  static const Color grey = Color(0xFF8B99AD);

  static const Color green = Color(0xFF32D69F);
  static const Color red = Color(0xFFEF3155);
}


class BiometricGuard extends StatelessWidget {
  const BiometricGuard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(

    );
  }
}



class OrangeButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback onTap;

  const OrangeButton({
    super.key,
    required this.text,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 45,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              AppColors.orange,
              AppColors.orange2,
            ],
          ),
          borderRadius: BorderRadius.circular(15),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55FF7414),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: Colors.white,
              size: 19,
            ),
            const SizedBox(width: 9),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}



class RedButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback onTap;

  const RedButton({
    super.key,
    required this.text,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 43,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55EF3155),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: Colors.white,
              size: 16,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}



class BreakButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool isOnBreak;

  const BreakButton({
    super.key,
    required this.onTap,
    this.isOnBreak = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 43,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF1B293D),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF34445C),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isOnBreak
                  ? Icons.play_arrow_rounded
                  : Icons.coffee_outlined,
              color: Colors.white,
              size: 17,
            ),
            const SizedBox(width: 8),
            Text(
              isOnBreak ? 'Resume Work' : 'Take Break',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}



class AttendanceStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;

  const AttendanceStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Icon(
                icon,
                color: AppColors.orange,
                size: 16,
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 2),

          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.grey,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}



class EodCard extends StatelessWidget {
  final VoidCallback onTap;

  const EodCard({
    super.key,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily EOD Summary',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                SizedBox(height: 4),

                Text(
                  "Log today's accomplishments & blockers",
                  style: TextStyle(
                    color: AppColors.grey,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),

          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) =>
                  const UpdatePage(),
                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              );
            },
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
              ),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppColors.orange,
                    AppColors.orange2,
                  ],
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
                  Icon(
                    Icons.add,
                    color: Colors.white,
                    size: 16,
                  ),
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
    );
  }
}



class BiometricLogItem extends StatelessWidget {
  final String day;
  final String match;
  final String status;
  final String hours;
  final bool present;

  const BiometricLogItem({
    super.key,
    required this.day,
    required this.match,
    required this.status,
    required this.hours,
    this.present = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  match,
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: present
                      ? const Color(0xFF06382F)
                      : const Color(0xFF30270C),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: present
                        ? const Color(0xFF087C62)
                        : const Color(0xFF806000),
                  ),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: present
                        ? AppColors.green
                        : const Color(0xFFFFC329),
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(height: 4),

              Text(
                hours,
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}