import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/routes/app_routes.dart';
import '../core/core.dart';
import 'controllers/auth_controller.dart';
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
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final result = await _authController.login(
      email: emailController.text,
      password: passwordController.text,
    );

    if (!mounted) return;
    if (result.success) {
      Get.offAllNamed(
        result.nextRoute ?? AppRoutes.home,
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
                  Obx(
                    () => AppButton(
                      onPressed:
                          _authController.isLoading.value ? null : _handleLogin,
                      text: 'Login',
                      height: 47,
                      isLoading: _authController.isLoading.value,
                    ),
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
