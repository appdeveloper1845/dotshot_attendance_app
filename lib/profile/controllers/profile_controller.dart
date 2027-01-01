import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../models/user_profile_data.dart';

class ProfileController extends GetxController {
  final String? Function()? currentUserIdOverride;
  final Stream<UserProfileData> Function(String uid)? profileStreamOverride;

  ProfileController({this.currentUserIdOverride, this.profileStreamOverride});

  static const int maxAvatarBytes = 5 * 1024 * 1024;
  static const int maxInlineAvatarBytes = 150 * 1024;
  static const Set<String> allowedAvatarExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
  };
  static const Set<String> protectedIdentityFields = {
    'role',
    'userRole',
    'isAdmin',
    'permissions',
    'employeeId',
    'empId',
    'uid',
    'status',
    'createdAt',
  };
  final Rxn<UserProfileData> profile = Rxn<UserProfileData>();
  final RxBool isLoading = true.obs;
  final RxBool isSaving = false.obs;
  final RxnString errorMessage = RxnString();
  StreamSubscription<UserProfileData>? _profileSub;
  String? _subscribedUid;
  int _sessionGeneration = 0;

  String? get _currentUid {
    final override = currentUserIdOverride;
    if (override != null) return override();
    return Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
  }

  String? get subscribedUid => _subscribedUid;

  bool get hasActiveSubscription => _profileSub != null;

  static bool canEditProfile({
    required String targetUid,
    required String? currentUid,
  }) {
    final target = targetUid.trim();
    final caller = currentUid?.trim() ?? '';
    return target.isNotEmpty && caller.isNotEmpty && target == caller;
  }

  static Map<String, dynamic> stripProtectedFields(Map<String, dynamic> data) {
    final sanitized = Map<String, dynamic>.from(data);
    sanitized.removeWhere((key, _) => protectedIdentityFields.contains(key));
    return sanitized;
  }

  static String? detectImageMimeType(List<int> bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }

  static String? mimeTypeForExtension(String fileName) {
    final dotIdx = fileName.lastIndexOf('.');
    final ext = dotIdx != -1
        ? fileName.substring(dotIdx + 1).toLowerCase()
        : '';
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return null;
    }
  }

  static String? validateAvatar({
    required String fileName,
    required int byteLength,
    List<int>? bytes,
  }) {
    if (byteLength <= 0) {
      return 'Selected image file is empty.';
    }
    if (byteLength > maxAvatarBytes) {
      return 'Profile image must be 5 MB or smaller.';
    }
    final expectedMime = mimeTypeForExtension(fileName);
    if (expectedMime == null) {
      return 'Only JPG, PNG, and WebP profile images are allowed.';
    }
    if (bytes != null) {
      if (bytes.length != byteLength) {
        return 'Selected image data is inconsistent. Please choose another image.';
      }
      final detectedMime = detectImageMimeType(bytes);
      if (detectedMime == null) {
        return 'Selected file is not a valid JPG, PNG, or WebP image.';
      }
      if (detectedMime != expectedMime) {
        return 'Image file extension does not match its actual format.';
      }
    }
    return null;
  }

  static String? buildInlineAvatarDataUri({
    required String? base64Payload,
    required List<int> bytes,
  }) {
    if (base64Payload == null || base64Payload.isEmpty) return null;
    if (bytes.isEmpty || bytes.length > maxInlineAvatarBytes) return null;
    final mime = detectImageMimeType(bytes);
    if (mime == null) return null;
    return 'data:$mime;base64,$base64Payload';
  }

  void initProfileSync({bool forceResubscribe = false}) {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      clearSession();
      isLoading.value = false;
      return;
    }

    if (!forceResubscribe && _subscribedUid == uid && _profileSub != null) {
      return;
    }

    final int activeGen = ++_sessionGeneration;
    bool isCurrent() =>
        activeGen == _sessionGeneration && _subscribedUid == uid;

    _profileSub?.cancel();
    _profileSub = null;
    _subscribedUid = uid;
    profile.value = null;
    errorMessage.value = null;
    isLoading.value = true;

    final stream = profileStreamOverride != null
        ? profileStreamOverride!(uid)
        : (Firebase.apps.isNotEmpty
              ? FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .snapshots()
                    .map(
                      (doc) => UserProfileData.fromFirestore(
                        doc.data(),
                        FirebaseAuth.instance.currentUser,
                      ),
                    )
              : const Stream<UserProfileData>.empty());

    _profileSub = stream.listen(
      (data) {
        if (!isCurrent()) return;
        profile.value = data;
        isLoading.value = false;
      },
      onError: (err) {
        if (!isCurrent()) return;
        errorMessage.value = 'Error loading profile';
        isLoading.value = false;
        debugPrint('ProfileController stream error: $err');
      },
    );
  }

  void clearSession() {
    _sessionGeneration++;
    _profileSub?.cancel();
    _profileSub = null;
    _subscribedUid = null;
    profile.value = null;
    isLoading.value = true;
    isSaving.value = false;
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
