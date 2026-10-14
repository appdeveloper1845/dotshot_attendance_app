import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'core/controllers/theme_controller.dart';
import 'core/theme/app_theme.dart';
import 'services/network_connectivity_service.dart';
import 'services/notification_service.dart';
import 'services/widgets/network_connectivity_wrapper.dart';
import 'splash_screen/splash_screen_page.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Register background message handler before runApp()
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  await NotificationService.instance.initialize();
  await NetworkConnectivityService.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      notifier: ThemeController.instance,
      child: ListenableBuilder(
        listenable: ThemeController.instance,
        builder: (context, _) {
          final themeController = ThemeController.of(context);
          return MaterialApp(
            navigatorKey: NotificationService.navigatorKey,
            debugShowCheckedModeBanner: false,
            title: 'Dot Shot Digital Attendance',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeController.themeMode,
            builder: (context, child) {
              return NetworkConnectivityWrapper(
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const SplashScreenPage(),
          );
        },
      ),
    );
  }
}
