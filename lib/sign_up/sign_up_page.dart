import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../common_widget/app_date_scroll_picker.dart';
import '../core/core.dart';
import '../core/services/notification_service.dart';
import '../face_registration/face_registration_page.dart';
import 'widgets/birthday_date_picker_field.dart';
import 'widgets/joining_date_picker_field.dart';
import 'widgets/sign_up_footer.dart';
import 'widgets/sign_up_header.dart';

export 'widgets/birthday_date_picker_field.dart';
export 'widgets/joining_date_picker_field.dart';
export 'widgets/sign_up_footer.dart';
export 'widgets/sign_up_header.dart';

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
  final TextEditingController birthdayController = TextEditingController();
  final TextEditingController joiningDateController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  DateTime? _selectedBirthday;
  DateTime? _selectedJoiningDate;
  bool _isLoading = false;

  @override
  void dispose() {
    nameController.dispose();
    mobileController.dispose();
    emailController.dispose();
    birthdayController.dispose();
    joiningDateController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // Wheel Scroller Birthday Picker Function
  Future<void> _selectBirthday(BuildContext context) async {
    final DateTime? picked = await showAppDateScrollPicker(
      context,
      initialDate: _selectedBirthday,
      title: 'Select Birthday',
    );

    if (picked != null) {
      setState(() {
        _selectedBirthday = picked;
        birthdayController.text =
            "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }

  // Date Picker Dialogue Function for Joining Date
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

      final String empId = 'EMP-${uid.length >= 6 ? uid.substring(uid.length - 6).toUpperCase() : uid.toUpperCase()}';

      // Firestore me Document create kar rahe hain With Joining Date & Birthday
      final Map<String, dynamic> userData = {
        'Username': username,
        'username': username,
        'name': username,
        'MobileNumber': mobileNumber,
        'mobileNumber': mobileNumber,
        'phone': mobileNumber,
        'phoneNumber': mobileNumber,
        'EmailAddress': emailAddress,
        'email': emailAddress,
        'uid': uid,
        'empId': empId,
        'employeeId': empId,
        'role': 'employee',
        'status': 'Active',
        'department': 'General',
        'designation': 'Staff',
        'faceRegistered': false,
        'joiningDate': _selectedJoiningDate != null
            ? Timestamp.fromDate(_selectedJoiningDate!)
            : FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (_selectedBirthday != null) {
        userData['birthday'] = Timestamp.fromDate(_selectedBirthday!);
      }

      await FirebaseFirestore.instance.collection('users').doc(uid).set(userData);

      // Sync token and trigger signup notification
      NotificationService.instance.updateTokenForCurrentUser();
      NotificationService.instance.showSignUpSuccessNotification(
        targetUid: uid,
        employeeId: empId,
        employeeName: username,
      );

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
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.horizontalPadding,
              vertical: AppConstants.defaultPadding,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SignUpHeader(),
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

                  // Birthday Field (Scroll to set)
                  BirthdayDatePickerField(
                    controller: birthdayController,
                    onTap: () => _selectBirthday(context),
                  ),
                  const SizedBox(height: 14),

                  // Joining Date Field
                  JoiningDatePickerField(
                    controller: joiningDateController,
                    onTap: () => _selectJoiningDate(context),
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

                  // Sign In Footer
                  const SignUpFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}