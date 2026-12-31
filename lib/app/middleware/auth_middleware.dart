import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../routes/app_routes.dart';

/// Guards authenticated employee routes against unauthenticated navigation.
///
/// Fails closed by redirecting unauthenticated callers to [AppRoutes.login].
/// Never attach this middleware to [AppRoutes.splash], [AppRoutes.login],
/// [AppRoutes.signUp], [AppRoutes.helpAndSupport], or [AppRoutes.privacyPolicy].
class AuthMiddleware extends GetMiddleware {
  final bool Function()? isAuthenticatedOverride;

  AuthMiddleware({this.isAuthenticatedOverride});

  @override
  int? get priority => 1;

  bool _isAuthenticated() {
    final override = isAuthenticatedOverride;
    if (override != null) return override();
    if (Firebase.apps.isEmpty) return false;
    return FirebaseAuth.instance.currentUser != null;
  }

  @override
  RouteSettings? redirect(String? route) {
    if (!_isAuthenticated()) {
      return const RouteSettings(name: AppRoutes.login);
    }
    return null;
  }
}
