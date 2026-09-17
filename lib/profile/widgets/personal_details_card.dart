import 'package:flutter/material.dart';

import 'profile_section_header.dart';

class PersonalDetailsCard extends StatelessWidget {
  final String phone;
  final String department;
  final String joiningDate;
  final String? birthday;

  const PersonalDetailsCard({
    super.key,
    required this.phone,
    required this.department,
    required this.joiningDate,
    this.birthday,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool hasDepartment = department.isNotEmpty && department != 'N/A';
    final bool hasBirthday = birthday != null &&
        birthday!.isNotEmpty &&
        birthday != 'N/A';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        children: [
          DetailRow(
            icon: Icons.phone_outlined,
            title: 'Phone Number',
            value: phone,
          ),
          if (hasDepartment) ...[
            const CustomDivider(),
            DetailRow(
              icon: Icons.work_outline_rounded,
              title: 'Department',
              value: department,
            ),
          ],
          if (hasBirthday) ...[
            const CustomDivider(),
            DetailRow(
              icon: Icons.cake_outlined,
              title: 'Birthday',
              value: birthday!,
            ),
          ],
          const CustomDivider(),
          DetailRow(
            icon: Icons.calendar_today_outlined,
            title: 'Joining Date',
            value: joiningDate,
          ),
        ],
      ),
    );
  }
}

class DetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const DetailRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colorScheme.primary, size: 19),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
