import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../change_password/change_password_page.dart';
import '../core/core.dart';
import '../face_registration/face_registration_page.dart';
import '../navigation_bar/navigation_bar_page.dart';
import '../sign_up/sign_up_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  bool _isLoading  = false ;
  
  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading  = true ;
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
        // Check whether this UID already has a registered face
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .get();

        final data = userDoc.data();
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
      if(mounted){
        setState(() {
          _isLoading  = false ;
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
            physics: BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: AppConstants.horizontalPadding,
              vertical: AppConstants.defaultPadding,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Welcome Back",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),

                  Text(
                    "Sign in to continue to your account",
                    style: TextStyle(
                      color: context.appColors.textSecondary,
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                    ),
                  ),

                  SizedBox(height: 36),

                  // Email Field
                  AppTextField(
                    controller: emailController,
                    label: "Email Address",
                    hintText: "Enter your email",
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: AppValidators.validateEmail,
                  ),

                  SizedBox(height: 10),

                  // Password Field
                  AppTextField(
                    controller: passwordController,
                    label: "Password",
                    hintText: 'Enter a password',
                    prefixIcon: Icons.lock_outline,
                    isPassword: true,
                    validator: AppValidators.validatePassword,
                  ),

                  SizedBox(height: 7),

                  // Forgot Password
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () {
                        UIHelpers.showSuccessSnackBar(
                          context,
                          'Password reset link sent to your email',
                        );
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ChangePasswordPage(),
                          ),
                        );
                      },
                      child: Text(
                        "Forgot Password?",
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 27),
                  // Login Button
                  AppButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    text: 'Login',
                    height: 47,
                    isLoading: _isLoading,
                  ),
                  SizedBox(height: 15),
                  Center(
                    child: RichText(
                      text: TextSpan(
                        text: "Don't have an account? ",
                        style: TextStyle(
                          color: context.appColors.textSecondary,
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: "Sign up",
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () {
                                Navigator.push(
                                  context,
                                  PageRouteBuilder(
                                    pageBuilder: (context, _, _) =>
                                        SignUpPage(),
                                    transitionDuration: Duration.zero,
                                    reverseTransitionDuration: Duration.zero,
                                  ),
                                );
                              },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
