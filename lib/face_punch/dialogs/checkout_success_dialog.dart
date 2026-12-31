import 'package:flutter/material.dart';

import '../../core/config/face_recognition_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

void showCheckOutSuccessDialog(
  BuildContext context, {
  String finalStatus = 'Day Completed',
  String? workingHours,
  double matchPercentage = 99.0,
  double? distanceMeters,
  DateTime? checkInTime,
  DateTime? checkOutTime,
  int workSeconds = 0,
}) {
  final appColors = context.appColors;

  String formatClock(DateTime time) {
    final hour = time.hour > 12
        ? time.hour - 12
        : time.hour == 0
            ? 12
            : time.hour;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final secs = totalSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}';
  }

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) {
      return Dialog(
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: appColors.card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 65,
                height: 65,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: appColors.green, width: 4),
                ),
                child: Icon(Icons.check, color: appColors.green, size: 38),
              ),
              const SizedBox(height: 18),
              Text(
                'Face Verified (${matchPercentage.toStringAsFixed(1)}% ≥ ${(FaceRecognitionConfig.matchThreshold * 100).round()}%)',
                style: TextStyle(
                  color: appColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: (finalStatus.toLowerCase().contains('half')
                          ? Colors.amber
                          : appColors.green)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Status: $finalStatus',
                  style: TextStyle(
                    color: finalStatus.toLowerCase().contains('half')
                        ? Colors.amber
                        : appColors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Total Working Hours\n${workingHours ?? formatDuration(workSeconds)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: appColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                distanceMeters != null
                    ? 'GPS: ${distanceMeters.toStringAsFixed(1)} m from office (≤ 50 m)'
                    : 'GPS: Office Perimeter Verified (≤ 50 m)',
                style: TextStyle(
                  color: appColors.textSecondary,
                  fontSize: 10.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'In: ${checkInTime != null ? formatClock(checkInTime) : "--"} • Out: ${checkOutTime != null ? formatClock(checkOutTime) : "--"}',
                style: TextStyle(color: appColors.textMuted, fontSize: 10),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                },
                child: Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.orange, AppColors.orange2],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text(
                      'Done',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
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
