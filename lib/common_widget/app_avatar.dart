import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

class AppAvatar extends StatelessWidget {
  final File? file;
  final String? imageUrl;
  final double size;
  final Color? iconColor;
  final double? iconSize;

  const AppAvatar({
    super.key,
    this.file,
    this.imageUrl,
    this.size = 40,
    this.iconColor,
    this.iconSize,
  });

  /// Only permits HTTPS remote avatar URLs (rejects cleartext `http://`).
  static bool isAllowedNetworkUrl(String url) {
    final trimmed = url.trim();
    return trimmed.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final effectiveIconSize = iconSize ?? (size * 0.55);
    final effectiveIconColor =
        iconColor ?? Theme.of(context).colorScheme.primary;

    Widget fallbackIcon() {
      return Icon(
        Icons.person_rounded,
        color: effectiveIconColor,
        size: effectiveIconSize,
      );
    }

    if (file != null) {
      return Image.file(
        file!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallbackIcon(),
      );
    }

    final trimmed = imageUrl?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      // Check if it's Base64 image
      if (trimmed.startsWith('data:image') ||
          (!trimmed.startsWith('http') && trimmed.length > 200)) {
        try {
          final base64String =
              trimmed.contains(',') ? trimmed.split(',').last.trim() : trimmed;
          final bytes = base64Decode(base64String);
          return Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallbackIcon(),
          );
        } catch (_) {
          return fallbackIcon();
        }
      }

      // Check if it's a secure HTTPS Network URL
      if (isAllowedNetworkUrl(trimmed)) {
        return CachedNetworkImage(
          imageUrl: trimmed,
          width: size,
          height: size,
          fit: BoxFit.cover,
          placeholder: (context, url) => Skeletonizer(
            enabled: true,
            child: Container(
              width: size,
              height: size,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey,
              ),
            ),
          ),
          errorWidget: (context, url, error) => fallbackIcon(),
        );
      }
    }

    return fallbackIcon();
  }
}

