import 'dart:io';
import 'package:flutter/material.dart';

import '../../common_widget/app_avatar.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

class ProfileAvatarSelector extends StatelessWidget {
  final File? selectedImage;
  final String? currentPhotoUrl;
  final VoidCallback onCameraTap;

  const ProfileAvatarSelector({
    super.key,
    this.selectedImage,
    this.currentPhotoUrl,
    required this.onCameraTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            height: 110,
            width: 110,
            padding: const EdgeInsets.all(1),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.orange, AppColors.orangeLight],
              ),
            ),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.appColors.card,
              ),
              child: AppAvatar(
                file: selectedImage,
                imageUrl: currentPhotoUrl,
                size: 110,
                iconColor: AppColors.orange,
                iconSize: 58,
              ),
            ),
          ),
          GestureDetector(
            onTap: onCameraTap,
            child: Container(
              height: 34,
              width: 34,
              decoration: BoxDecoration(
                color: AppColors.orange,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
