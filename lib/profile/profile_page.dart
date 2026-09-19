import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../chat_box/chat_box_page.dart';
import '../core/controllers/eod_controller.dart';
import '../core/controllers/theme_controller.dart';
import '../edit_profile/edit_profile_page.dart';
import '../help_and_support/help_and_support_page.dart';
import '../login_page/login_page.dart';
import '../privacy_policy/privacy_policy_page.dart';
import '../services/notification_service.dart';
import 'dialogs/logout_dialog.dart';
import 'models/user_profile_data.dart';
import 'widgets/logout_button.dart';
import 'widgets/personal_details_card.dart';
import 'widgets/profile_header_card.dart';
import 'widgets/profile_section_header.dart';
import 'widgets/setting_tile.dart';

// Re-exports for backwards compatibility
export 'dialogs/logout_dialog.dart';
export 'models/user_profile_data.dart';
export 'widgets/logout_button.dart';
export 'widgets/personal_details_card.dart';
export 'widgets/profile_header_card.dart';
export 'widgets/profile_section_header.dart';
export 'widgets/setting_tile.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _profileStream;
  String? _subscribedUid;

  User? get _currentUser =>
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;

  @override
  void initState() {
    super.initState();
    _initProfileStream();
  }

  void _initProfileStream() {
    final user = _currentUser;
    if (user == null || Firebase.apps.isEmpty) {
      _subscribedUid = null;
      _profileStream = null;
      return;
    }

    if (_subscribedUid == user.uid && _profileStream != null) return;
    _subscribedUid = user.uid;

    _profileStream = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots();
  }

  void _checkUserChanges() {
    final currentUid = _currentUser?.uid;
    if (currentUid != _subscribedUid) {
      _initProfileStream();
    }
  }

  static void _navigateInstant(BuildContext context, Widget page) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, _, _) => page,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _checkUserChanges();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final themeController = ThemeController.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor:
            theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'My Profile',
          style: TextStyle(
            color: colorScheme.onSurface,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Divider(
            color: colorScheme.outline,
            height: 1.5,
            thickness: 1.5,
            indent: 0,
            endIndent: 0,
          ),
        ),
      ),
      body: SafeArea(
        child: _profileStream == null
            ? _buildScrollableBody(
                context,
                profile: UserProfileData.fromFirestore(null, _currentUser),
                themeController: themeController,
              )
            : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _profileStream,
                builder: (context, snapshot) {
                  final isLoading =
                      snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData;

                  if (snapshot.hasError) {
                    return const Center(child: Text('Error loading profile'));
                  }

                  final userData = snapshot.data?.data();
                  final profile = isLoading
                      ? UserProfileData.placeholder()
                      : UserProfileData.fromFirestore(userData, _currentUser);

                  return Skeletonizer(
                    enabled: isLoading,
                    child: _buildScrollableBody(
                      context,
                      profile: profile,
                      themeController: themeController,
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildScrollableBody(
    BuildContext context, {
    required UserProfileData profile,
    required ThemeController themeController,
  }) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(13, 18, 18, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // PROFILE HEADER CARD
          ProfileHeaderCard(
            name: profile.name,
            designation: profile.designation,
            email: profile.email,
            empId: profile.empId,
            photoUrl: profile.photoUrl,
            onEditProfile: () =>
                _navigateInstant(context, const EditProfilePage()),
          ),
          const SizedBox(height: 28),

          // PERSONAL DETAILS SECTION
          const SectionHeader(title: 'Personal Details'),
          const SizedBox(height: 11),
          PersonalDetailsCard(
            phone: profile.phone,
            department: profile.department,
            joiningDate: profile.joiningDate,
            birthday: profile.birthday,
          ),
          const SizedBox(height: 28),

          // SETTINGS SECTION
          const SectionHeader(title: 'Settings'),
          const SizedBox(height: 11),
          const NotificationSettingTile(),
          ListenableBuilder(
            listenable: themeController,
            builder: (context, child) {
              final colorScheme = Theme.of(context).colorScheme;
              return SettingTile(
                icon: Icons.brightness_auto_outlined,
                title: 'Match Device Theme',
                subtitle: 'Sync dark/light mode with system settings',
                trailing: Switch(
                  value: themeController.isSystemMode,
                  activeThumbColor: colorScheme.primary,
                  activeTrackColor: colorScheme.primary.withValues(alpha: 0.25),
                  onChanged: (value) {
                    if (value) {
                      themeController.setSystemTheme();
                    } else {
                      themeController.setThemeMode(
                        themeController.isDarkMode
                            ? ThemeMode.dark
                            : ThemeMode.light,
                      );
                    }
                  },
                ),
              );
            },
          ),
          ListenableBuilder(
            listenable: themeController,
            builder: (context, child) {
              final colorScheme = Theme.of(context).colorScheme;
              return SettingTile(
                icon: Icons.dark_mode_outlined,
                title: 'Dark Theme',
                subtitle: themeController.isSystemMode
                    ? 'Auto-synced with device'
                    : 'Enable dark mode interface',
                trailing: Switch(
                  value: themeController.isDarkMode,
                  activeThumbColor: colorScheme.primary,
                  activeTrackColor: colorScheme.primary.withValues(alpha: 0.25),
                  onChanged: (value) {
                    themeController.setThemeMode(
                      value ? ThemeMode.dark : ThemeMode.light,
                    );
                  },
                ),
              );
            },
          ),
          SettingTile(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Chat Box',
            subtitle: 'Connect with team & support',
            onTap: () => _navigateInstant(context, const ChatBoxPage()),
          ),
          SettingTile(
            icon: Icons.help_outline_rounded,
            title: 'Help & Support',
            subtitle: 'Get assistance from our team',
            onTap: () => _navigateInstant(context, const HelpAndSupportPage()),
          ),
          SettingTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            subtitle: 'Read our privacy policy',
            onTap: () => _navigateInstant(context, const PrivacyPolicyPage()),
          ),
          const SizedBox(height: 14),
          LogoutButton(
            onTap: () => showLogoutDialog(context),
          ),
        ],
      ),
    );
  }
}
