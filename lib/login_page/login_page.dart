import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/core.dart';
import '../face_registration/face_registration_page.dart';
import '../navigation_bar/navigation_bar_page.dart';
import '../services/notification_service.dart';
import 'widgets/login_footer.dart';
import 'widgets/login_header.dart';

export 'widgets/login_footer.dart';
export 'widgets/login_header.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    try {
      final UserCredential userCredential =
          await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final User? firebaseUser = userCredential.user;
      if (!mounted) return;
      if (firebaseUser != null) {
        // Sync FCM token with Firestore user document
        NotificationService.instance.updateTokenForCurrentUser();

        // Check whether this UID already has a registered face
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .get();

        final data = userDoc.data();
        final String? employeeId = (data?['employeeId'] ?? data?['empId']) as String?;
        final String? employeeName = (data?['name'] ?? data?['username'] ?? data?['Username']) as String? ?? firebaseUser.displayName;

        // Trigger Login notification
        NotificationService.instance.showLoginSuccessNotification(
          targetUid: firebaseUser.uid,
          employeeId: employeeId,
          employeeName: employeeName,
        );

        final bool isCurrentVersion =
            data?['faceModelVersion'] == FaceRecognitionConfig.currentModelVersion;
        final hasFace = userDoc.exists &&
            isCurrentVersion &&
            (data?['faceRegistered'] == true ||
                (data?['faceEmbedding'] is List &&
                    (data?['faceEmbedding'] as List).isNotEmpty));

        if (!mounted) return;
        if (!hasFace) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const FaceRegistrationPage(fromSignUp: true),
            ),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const NavigationBarPage(),
            ),
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Login Error: ${e.code}');

      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        e.message ?? 'Login failed',
      );
    } catch (e) {
      debugPrint('Error: $e');
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        'Something went wrong',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.horizontalPadding,
              vertical: AppConstants.defaultPadding,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LoginHeader(),
                  const SizedBox(height: 36),

                  // Email Field
                  AppTextField(
                    controller: emailController,
                    label: "Email Address",
                    hintText: "Enter your email",
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: AppValidators.validateEmail,
                  ),
                  const SizedBox(height: 10),

                  // Password Field
                  AppTextField(
                    controller: passwordController,
                    label: "Password",
                    hintText: 'Enter a password',
                    prefixIcon: Icons.lock_outline,
                    isPassword: true,
                    validator: AppValidators.validatePassword,
                  ),
                  const SizedBox(height: 7),

                  // Forgot Password
                  const LoginForgotPasswordButton(),
                  const SizedBox(height: 27),

                  // Login Button
                  AppButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    text: 'Login',
                    height: 47,
                    isLoading: _isLoading,
                  ),
                  const SizedBox(height: 15),

                  // Sign Up Footer
                  const LoginSignUpFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
