import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../app/bindings/shell_binding.dart';
import '../../app/routes/app_routes.dart';
import '../../core/config/face_recognition_config.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/services/notification_service.dart';

/// Result returned by [AuthController] actions for clean UI feedback.
class AuthActionResult {
  final bool success;
  final String? errorMessage;
  final String? nextRoute;
  final Object? nextArguments;

  const AuthActionResult({
    required this.success,
    this.errorMessage,
    this.nextRoute,
    this.nextArguments,
  });
}

/// Manages employee authentication actions and full logout session cleanup.
///
/// Does not register a duplicate `authStateChanges()` listener (FCM token sync
/// and live user notifications remain owned by [NotificationService]).
class AuthController extends GetxController {
  final Future<String> Function(String email, String password)? signInOverride;
  final Future<String> Function(String email, String password)? signUpOverride;
  final Future<void> Function(String email)? resetPasswordOverride;
  final Future<void> Function()? signOutOverride;
  final Future<void> Function(String uid, String? displayName)?
      beforeLogoutHook;
  final void Function()? clearSessionHook;

  AuthController({
    this.signInOverride,
    this.signUpOverride,
    this.resetPasswordOverride,
    this.signOutOverride,
    this.beforeLogoutHook,
    this.clearSessionHook,
  });

  final RxBool isLoading = false.obs;
  final RxBool isLoggingOut = false.obs;
  final RxnString errorMessage = RxnString();

  User? get currentUser =>
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

  bool get isAuthenticated => currentUser != null;

  /// Clears employee-scoped session state safely on logout or account switch.
  void clearEmployeeSession() {
    final customClear = clearSessionHook;
    if (customClear != null) {
      customClear();
      return;
    }
    EodController.instance.clearSession();
    ShellBinding.disposeSession();
  }

  /// Signs in using Firebase Auth without trimming or altering [password].
  Future<AuthActionResult> login({
    required String email,
    required String password,
  }) async {
    if (isLoading.value) {
      return const AuthActionResult(success: false);
    }

    isLoading.value = true;
    errorMessage.value = null;
    final cleanEmail = email.trim();

    try {
      String? uid;
      String? displayName;

      if (signInOverride != null) {
        uid = await signInOverride!(cleanEmail, password);
      } else {
        final credential =
            await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        uid = credential.user?.uid;
        displayName = credential.user?.displayName;
      }

      if (uid == null || uid.isEmpty) {
        return const AuthActionResult(
          success: false,
          errorMessage: 'Login failed',
        );
      }

      // Reset any prior session's EOD cache before loading the new account.
      EodController.instance.clearSession();

      if (Firebase.apps.isNotEmpty && signInOverride == null) {
        NotificationService.instance.updateTokenForCurrentUser();

        final userDoc =
            await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final data = userDoc.data();
        final String? employeeId =
            (data?['employeeId'] ?? data?['empId']) as String?;
        final String? employeeName =
            (data?['name'] ?? data?['username'] ?? data?['Username'])
                    as String? ??
                displayName;

        NotificationService.instance.showLoginSuccessNotification(
          targetUid: uid,
          employeeId: employeeId,
          employeeName: employeeName,
        );

        final bool isCurrentVersion = data?['faceModelVersion'] ==
            FaceRecognitionConfig.currentModelVersion;
        final bool hasFace = userDoc.exists &&
            isCurrentVersion &&
            (data?['faceRegistered'] == true ||
                (data?['faceEmbedding'] is List &&
                    (data?['faceEmbedding'] as List).isNotEmpty));

        // Bind EOD stream to the newly authenticated employee UID.
        EodController.instance.syncWithUser(uid);

        if (!hasFace) {
          return const AuthActionResult(
            success: true,
            nextRoute: AppRoutes.faceRegistration,
            nextArguments: {'fromSignUp': true},
          );
        }
      } else {
        EodController.instance.syncWithUser(uid);
      }

      return const AuthActionResult(
        success: true,
        nextRoute: AppRoutes.home,
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('Login Error: ${e.code}');
      final msg = e.message ?? 'Login failed';
      errorMessage.value = msg;
      return AuthActionResult(success: false, errorMessage: msg);
    } catch (e) {
      debugPrint('Login Error: $e');
      const msg = 'Something went wrong';
      errorMessage.value = msg;
      return const AuthActionResult(success: false, errorMessage: msg);
    } finally {
      isLoading.value = false;
    }
  }

  /// Registers a new employee account preserving the existing Firestore schema.
  /// Never trims or transforms [password].
  Future<AuthActionResult> signUp({
    required String name,
    required String mobileNumber,
    required String email,
    required String password,
    DateTime? birthday,
    DateTime? joiningDate,
  }) async {
    if (isLoading.value) {
      return const AuthActionResult(success: false);
    }

    isLoading.value = true;
    errorMessage.value = null;

    final username = name.trim();
    final cleanMobile = mobileNumber.trim();
    final cleanEmail = email.trim();

    try {
      String uid;
      if (signUpOverride != null) {
        uid = await signUpOverride!(cleanEmail, password);
      } else {
        final userCredential =
            await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        uid = userCredential.user!.uid;
      }

      final String empId =
          'EMP-${uid.length >= 6 ? uid.substring(uid.length - 6).toUpperCase() : uid.toUpperCase()}';

      if (Firebase.apps.isNotEmpty && signUpOverride == null) {
        final Map<String, dynamic> userData = {
          'Username': username,
          'username': username,
          'name': username,
          'MobileNumber': cleanMobile,
          'mobileNumber': cleanMobile,
          'phone': cleanMobile,
          'phoneNumber': cleanMobile,
          'EmailAddress': cleanEmail,
          'email': cleanEmail,
          'uid': uid,
          'empId': empId,
          'employeeId': empId,
          'role': 'employee',
          'status': 'Active',
          'department': 'General',
          'designation': 'Staff',
          'faceRegistered': false,
          'joiningDate': joiningDate != null
              ? Timestamp.fromDate(joiningDate)
              : FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (birthday != null) {
          userData['birthday'] = Timestamp.fromDate(birthday);
        }

        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set(userData);

        NotificationService.instance.updateTokenForCurrentUser();
        NotificationService.instance.showSignUpSuccessNotification(
          targetUid: uid,
          employeeId: empId,
          employeeName: username,
        );
      }

      EodController.instance.clearSession();
      EodController.instance.syncWithUser(uid);

      return const AuthActionResult(
        success: true,
        nextRoute: AppRoutes.faceRegistration,
        nextArguments: {'fromSignUp': true},
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth Error: ${e.code}');
      final msg = e.message ?? 'Something went wrong';
      errorMessage.value = msg;
      return AuthActionResult(success: false, errorMessage: msg);
    } catch (e) {
      debugPrint('SignUp Error: $e');
      const msg = 'Something went wrong';
      errorMessage.value = msg;
      return const AuthActionResult(success: false, errorMessage: msg);
    } finally {
      isLoading.value = false;
    }
  }

  /// Sends a Firebase Auth password reset link.
  Future<AuthActionResult> sendPasswordReset(String email) async {
    final cleanEmail = email.trim();
    try {
      if (resetPasswordOverride != null) {
        await resetPasswordOverride!(cleanEmail);
      } else {
        await FirebaseAuth.instance.sendPasswordResetEmail(email: cleanEmail);
      }
      return const AuthActionResult(success: true);
    } on FirebaseAuthException catch (e) {
      return AuthActionResult(
        success: false,
        errorMessage: e.message ?? 'Failed to send reset link.',
      );
    } catch (_) {
      return const AuthActionResult(
        success: false,
        errorMessage: 'Failed to send reset link. Please try again.',
      );
    }
  }

  /// Performs complete, safe employee logout and session cleanup.
  ///
  /// Preserves global services (`ThemeController`, `NetworkConnectivityService`,
  /// `NotificationService` singleton) while cancelling employee-scoped streams,
  /// clearing cached EOD state, and disposing session-scoped shell dependencies.
  Future<AuthActionResult> logout() async {
    if (isLoggingOut.value) {
      return const AuthActionResult(success: false);
    }

    isLoggingOut.value = true;
    try {
      final user = currentUser;
      if (beforeLogoutHook != null) {
        await beforeLogoutHook!(user?.uid ?? '', user?.displayName);
      } else if (user != null) {
        await NotificationService.instance.showLogoutNotification(
          targetUid: user.uid,
          employeeName: user.displayName,
        );
      }

      if (signOutOverride != null) {
        await signOutOverride!();
      } else {
        await NotificationService.instance.onUserLogout();
        await FirebaseAuth.instance.signOut();
      }

      clearEmployeeSession();

      return const AuthActionResult(
        success: true,
        nextRoute: AppRoutes.login,
      );
    } catch (e) {
      debugPrint('Logout Error: $e');
      return const AuthActionResult(
        success: false,
        errorMessage: 'Unable to sign out. Please try again.',
      );
    } finally {
      isLoggingOut.value = false;
    }
  }
}
