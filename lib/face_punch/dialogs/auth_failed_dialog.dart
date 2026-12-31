import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

void showAuthenticationFailedDialog(
  BuildContext context, {
  required String actionName,
  required String employeeId,
}) {
  final colors = context.appColors;
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      backgroundColor: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      title: const Row(
        children: [
          Icon(Icons.gpp_bad_rounded, color: Colors.redAccent, size: 28),
          SizedBox(width: 10),
          Flexible(
            child: Text(
              'Face Auth Rejected',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Text(
        '$actionName Rejected: Detected face does not match the logged-in user account ($employeeId). You cannot mark attendance on behalf of another user.',
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 13,
          height: 1.4,
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Dismiss'),
        ),
      ],
    ),
  );
}
