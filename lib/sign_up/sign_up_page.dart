import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/routes/app_routes.dart';
import '../common_widget/app_date_scroll_picker.dart';
import '../core/core.dart';
import '../login_page/controllers/auth_controller.dart';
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
  late final AuthController _authController;

  @override
  void initState() {
    super.initState();
    _authController = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : Get.put<AuthController>(AuthController());
  }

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

    final result = await _authController.signUp(
      name: nameController.text,
      mobileNumber: mobileController.text,
      email: emailController.text,
      password: passwordController.text,
      birthday: _selectedBirthday,
      joiningDate: _selectedJoiningDate,
    );

    if (!mounted) return;
    if (result.success) {
      UIHelpers.showSuccessSnackBar(context, 'Account created successfully!');
      Get.offAllNamed(
        result.nextRoute ?? AppRoutes.faceRegistration,
        arguments: result.nextArguments,
      );
    } else if (result.errorMessage != null) {
      UIHelpers.showErrorSnackBar(context, result.errorMessage!);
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
                  Obx(
                    () => AppButton(
                      isLoading: _authController.isLoading.value,
                      onPressed: _authController.isLoading.value
                          ? null
                          : _handleSignUp,
                      text: 'Sign Up',
                      height: 47,
                    ),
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