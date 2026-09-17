import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/core.dart';
import '../face_registration/face_registration_page.dart';
import '../login_page/login_page.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController mobileController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController joiningDateController = TextEditingController();
  DateTime? _selectedJoiningDate;
  bool _isLoading = false;

  @override
  void dispose() {
    nameController.dispose();
    mobileController.dispose();
    emailController.dispose();
    passwordController.dispose();
    joiningDateController.dispose();
    super.dispose();
  }

  // Date Picker Dialogue Function
  Future<void> _selectJoiningDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );

    if (picked != null) {
      setState(() {
        _selectedJoiningDate = picked;
        joiningDateController.text =
        "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }

  Future<void> _handleSignUp() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final username = nameController.text.trim();
    final mobileNumber = mobileController.text.trim();
    final emailAddress = emailController.text.trim();
    final password = passwordController.text.trim();

    try {
      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: emailAddress,
        password: password,
      );
      final uid = userCredential.user!.uid;
      // Firestore me Document create kar rahe hain With Joining Date
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'Username': username,
        'MobileNumber': mobileNumber,
        'EmailAddress': emailAddress,
        'uid': uid,
        'faceRegistered': false,
        'joiningDate': _selectedJoiningDate != null
            ? Timestamp.fromDate(_selectedJoiningDate!)
            : FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      UIHelpers.showSuccessSnackBar(context, 'Account created successfully!');
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const FaceRegistrationPage(fromSignUp: true),
        ),
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth Error: ${e.code}');
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(context, e.message ?? 'Something went wrong');
    } catch (e) {
      debugPrint('Error: $e');
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(context, 'Something went wrong');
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
                    "Create Account",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    "Sign up to get started with your account",
                    style: TextStyle(
                      color: context.appColors.textSecondary,
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 36),

                  // Full Name
                  AppTextField(
                    controller: nameController,
                    label: "Full Name",
                    hintText: "Enter your name",
                    prefixIcon: Icons.person_outline_rounded,
                    validator: (val) =>
                        AppValidators.validateRequired(val, 'your name'),
                  ),
                  const SizedBox(height: 14),

                  // Mobile Number
                  AppTextField(
                    controller: mobileController,
                    label: "Mobile Number",
                    hintText: "Enter your mobile number",
                    prefixIcon: Icons.phone_android_outlined,
                    keyboardType: TextInputType.phone,
                    validator: AppValidators.validatePhone,
                  ),
                  const SizedBox(height: 14),

                  // Email Address
                  AppTextField(
                    controller: emailController,
                    label: "Email Address",
                    hintText: "Enter your email",
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: AppValidators.validateEmail,
                  ),
                  const SizedBox(height: 14),

                  // Joining Date Field
                  GestureDetector(
                    onTap: () => _selectJoiningDate(context),
                    child: AbsorbPointer(
                      child: AppTextField(
                        controller: joiningDateController,
                        label: "Joining Date",
                        hintText: "Select joining date",
                        prefixIcon: Icons.calendar_today_outlined,
                        validator: (val) =>
                            AppValidators.validateRequired(val, 'joining date'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Password
                  AppTextField(
                    controller: passwordController,
                    label: "Password",
                    hintText: "Enter a password",
                    prefixIcon: Icons.lock_outline,
                    isPassword: true,
                    validator: AppValidators.validatePassword,
                  ),
                  const SizedBox(height: 32),

                  // Sign Up Button
                  AppButton(
                    isLoading: _isLoading,
                    onPressed: _isLoading ? null : _handleSignUp,
                    text: 'Sign Up',
                    height: 47,
                  ),
                  const SizedBox(height: 15),
                  Center(
                    child: RichText(
                      text: TextSpan(
                        text: "Already have an account? ",
                        style: TextStyle(
                          color: context.appColors.textSecondary,
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: "Sign in",
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () {
                                Navigator.pushReplacement(
                                  context,
                                  PageRouteBuilder(
                                    pageBuilder: (context, _, _) =>
                                    const LoginPage(),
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