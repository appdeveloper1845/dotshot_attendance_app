import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

class FaceRegistrationCameraView extends StatelessWidget {
  final CameraController? cameraController;
  final bool isCameraReady;
  final bool faceDetected;
  final String detectionStatus;

  const FaceRegistrationCameraView({
    super.key,
    required this.cameraController,
    required this.isCameraReady,
    required this.faceDetected,
    required this.detectionStatus,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      children: [
        Center(
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              color: Colors.black,
              shape: BoxShape.circle,
              border: Border.all(
                color: faceDetected ? AppColors.green : AppColors.orange,
                width: 3.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: (faceDetected ? AppColors.green : AppColors.orange)
                      .withValues(alpha: 0.25),
                  blurRadius: 20,
                ),
              ],
            ),
            child: ClipOval(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (isCameraReady && cameraController != null)
                    SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width:
                              cameraController!.value.previewSize?.height ??
                              260,
                          height:
                              cameraController!.value.previewSize?.width ??
                              260,
                          child: CameraPreview(cameraController!),
                        ),
                      ),
                    )
                  else
                    Skeletonizer(
                      enabled: true,
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black45,
                        ),
                      ),
                    ),

                  // Target Overlay lines
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Status Message
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                faceDetected
                    ? Icons.check_circle_rounded
                    : Icons.center_focus_weak,
                color: faceDetected ? AppColors.green : AppColors.orange,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                detectionStatus,
                style: TextStyle(
                  color: faceDetected ? AppColors.green : colors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
