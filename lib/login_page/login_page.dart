import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/core.dart';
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
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => NavigationBarPage(),
          ),
        );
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

  Future<void> _handleForgotPassword() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      UIHelpers.showErrorSnackBar(
        context,
        'Please enter your email in the email field first',
      );
      return;
    }

    final emailError = AppValidators.validateEmail(email);
    if (emailError != null) {
      UIHelpers.showErrorSnackBar(context, emailError);
      return;
    }

    final confirmed = await UIHelpers.showConfirmationDialog(
      context: context,
      title: 'Reset Password',
      message: 'Send a password reset link to $email?',
      confirmLabel: 'Send Reset Link',
    );

    if (confirmed != true) return;

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      UIHelpers.showSuccessSnackBar(
        context,
        'Password reset link sent to $email',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String errorMsg = e.message ?? 'Failed to send password reset email';
      if (e.code == 'user-not-found') {
        errorMsg = 'No user registered with this email address.';
      } else if (e.code == 'invalid-email') {
        errorMsg = 'Please enter a valid email address.';
      }
      UIHelpers.showErrorSnackBar(context, errorMsg);
    } catch (e) {
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        'An unexpected error occurred. Please try again.',
      );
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
                      onTap: _isLoading ? null : _handleForgotPassword,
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
