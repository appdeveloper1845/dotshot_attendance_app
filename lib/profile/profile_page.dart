import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../common_widget/app_avatar.dart';
import '../core/constants/app_colors.dart';
import '../core/controllers/eod_controller.dart';
import '../core/controllers/theme_controller.dart';
import '../core/widgets/app_button.dart';
import '../edit_profile/edit_profile_page.dart';
import '../help_and_support/help_and_support_page.dart';
import '../login_page/login_page.dart';
import '../privacy_policy/privacy_policy_page.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Immutable model holding parsed profile data for efficient rendering and zero redundant parsing.
@immutable
class UserProfileData {
  final String name;
  final String designation;
  final String email;
  final String empId;
  final String? photoUrl;
  final String phone;
  final String department;
  final String joiningDate;

  const UserProfileData({
    this.name = 'User',
    this.designation = '',
    this.email = 'N/A',
    this.empId = 'N/A',
    this.photoUrl,
    this.phone = 'N/A',
    this.department = '',
    this.joiningDate = 'N/A',
  });

  factory UserProfileData.fromFirestore(
    Map<String, dynamic>? data,
    User? fallbackUser,
  ) {
    if (data == null) {
      return UserProfileData(
        name: fallbackUser?.displayName?.trim().isNotEmpty == true
            ? fallbackUser!.displayName!.trim()
            : 'User',
        email: fallbackUser?.email ?? 'N/A',
        photoUrl: fallbackUser?.photoURL,
      );
    }

    final rawName = data['Username']?.toString().trim();
    final rawDesignation = data['Designation']?.toString().trim();
    final rawDepartment = data['Department']?.toString().trim();
    final rawEmail = data['EmailAddress']?.toString().trim();
    final rawPhone = data['MobileNumber']?.toString().trim();
    final rawEmpId = (data['empId'] ?? data['employeeId'])?.toString().trim();

    final dynamic rawJoiningDate = data['joiningDate'] ?? data['JoiningDate'];

    return UserProfileData(
      name: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (fallbackUser?.displayName?.trim().isNotEmpty == true
                ? fallbackUser!.displayName!.trim()
                : 'User'),
      designation:
          (rawDesignation != null &&
              rawDesignation.isNotEmpty &&
              rawDesignation != 'N/A')
          ? rawDesignation
          : '',
      email: (rawEmail != null && rawEmail.isNotEmpty)
          ? rawEmail
          : (fallbackUser?.email ?? 'N/A'),
      empId: (rawEmpId != null && rawEmpId.isNotEmpty) ? rawEmpId : 'N/A',
      phone: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : 'N/A',
      department:
          (rawDepartment != null &&
              rawDepartment.isNotEmpty &&
              rawDepartment != 'N/A')
          ? rawDepartment
          : '',
      photoUrl:
          data['photoUrl']?.toString() ??
          data['profileImage']?.toString() ??
          fallbackUser?.photoURL,
      joiningDate: _formatDate(rawJoiningDate),
    );
  }

  static String _formatDate(dynamic dateData) {
    if (dateData == null) return 'N/A';
    if (dateData is Timestamp) {
      final date = dateData.toDate();
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();
      return '$day/$month/$year';
    }
    if (dateData is String && dateData.trim().isNotEmpty) {
      return dateData.trim();
    }
    return 'N/A';
  }

  factory UserProfileData.placeholder() {
    return const UserProfileData(
      name: 'User Full Name',
      designation: 'Designation Title',
      email: 'user.address@dotshot.com',
      empId: 'EMP-00000',
      phone: '+91 90000 00000',
      department: 'Technology Department',
      photoUrl: null,
      joiningDate: '01/01/2026',
    );
  }
}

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
                      : UserProfileData.fromFirestore(
                          userData,
                          _currentUser,
                        );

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
          ),
          const SizedBox(height: 28),

          // // BIOMETRICS SECTION
          // const SectionHeader(title: 'Biometrics & Attendance'),
          // const SizedBox(height: 11),
          // SettingTile(
          //   icon: Icons.face_retouching_natural_rounded,
          //   title: 'Face ID Registration',
          //   subtitle: 'Register or update your biometric face data',
          //   trailing: Container(
          //     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          //     decoration: BoxDecoration(
          //       color: AppColors.orange.withValues(alpha: 0.12),
          //       borderRadius: BorderRadius.circular(8),
          //       border: Border.all(
          //         color: AppColors.orange.withValues(alpha: 0.35),
          //       ),
          //     ),
          //     child: const Text(
          //       'Enroll / Update',
          //       style: TextStyle(
          //         color: AppColors.orange,
          //         fontSize: 10.5,
          //         fontWeight: FontWeight.w800,
          //       ),
          //     ),
          //   ),
          //   onTap: () async {
          //     await Navigator.push(
          //       context,
          //       MaterialPageRoute(
          //         builder: (context) => FaceRegistrationPage(
          //           initialEmployeeId: profile.empId,
          //           initialName: profile.name,
          //         ),
          //       ),
          //     );
          //     if (mounted) setState(() {});
          //   },
          // ),
          // const SizedBox(height: 28),

          // SETTINGS SECTION
          const SectionHeader(title: 'Settings'),
          const SizedBox(height: 11),
          const _NotificationSettingTile(),
          ListenableBuilder(
            listenable: themeController,
            builder: (context, child) {
              final colorScheme = Theme.of(context).colorScheme;
              return SettingTile(
                icon: Icons.brightness_auto_outlined,
                title: 'Match Device Theme',
                subtitle: 'Auto switch when Dark Mode is enabled on device',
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
          LogoutButton(onTap: () => _showLogoutDialog(context)),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(context: context, builder: (context) => const LogoutDialog());
  }
}

/// Isolated notification setting tile to prevent full-page rebuilds on toggle.
class _NotificationSettingTile extends StatefulWidget {
  const _NotificationSettingTile();

  @override
  State<_NotificationSettingTile> createState() =>
      _NotificationSettingTileState();
}

class _NotificationSettingTileState extends State<_NotificationSettingTile> {
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SettingTile(
      icon: Icons.notifications_none_rounded,
      title: 'Notifications',
      subtitle: 'Receive attendance reminders',
      trailing: Switch(
        value: _notifications,
        activeThumbColor: colorScheme.primary,
        activeTrackColor: colorScheme.primary.withValues(alpha: 0.25),
        onChanged: (value) {
          setState(() {
            _notifications = value;
          });
        },
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;

  const SectionHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Text(
      title,
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class ProfileHeaderCard extends StatelessWidget {
  final String name;
  final String designation;
  final String email;
  final String empId;
  final String? photoUrl;
  final VoidCallback onEditProfile;

  const ProfileHeaderCard({
    super.key,
    required this.name,
    required this.designation,
    required this.email,
    required this.empId,
    this.photoUrl,
    required this.onEditProfile,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF171D2A), Color(0xFF0C111A)]
              : const [Color(0xFFFFFFFF), Color(0xFFF4F6F8)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: colorScheme.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 25,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 110,
            width: 110,
            padding: const EdgeInsets.all(1),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppColors.orange, Color(0xFFFF9B4A)],
              ),
            ),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.cardColor,
              ),
              child: AppAvatar(
                imageUrl: photoUrl,
                size: 96,
                iconColor: colorScheme.primary,
                iconSize: 55,
              ),
            ),
          ),
          const SizedBox(height: 15),
          Text(
            name,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (designation.isNotEmpty && designation != 'N/A') ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.orange.withValues(alpha: 0.30),
                ),
              ),
              child: Text(
                designation,
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            email,
            style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 18),
          AppButton(onPressed: onEditProfile, text: 'Edit Profile', height: 48),
        ],
      ),
    );
  }
}

class PersonalDetailsCard extends StatelessWidget {
  final String phone;
  final String department;
  final String joiningDate;

  const PersonalDetailsCard({
    super.key,
    required this.phone,
    required this.department,
    required this.joiningDate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool hasDepartment = department.isNotEmpty && department != 'N/A';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        children: [
          DetailRow(
            icon: Icons.phone_outlined,
            title: 'Phone Number',
            value: phone,
          ),
          if (hasDepartment) ...[
            const CustomDivider(),
            DetailRow(
              icon: Icons.work_outline_rounded,
              title: 'Department',
              value: department,
            ),
          ],
          const CustomDivider(),
          DetailRow(
            icon: Icons.calendar_today_outlined,
            title: 'Joining Date',
            value: joiningDate,
          ),
        ],
      ),
    );
  }
}

class DetailRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const DetailRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colorScheme.primary, size: 19),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  const SettingTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: colorScheme.outline),
        ),
        child: Row(
          children: [
            Container(
              height: 43,
              width: 43,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: colorScheme.primary, size: 20),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
            trailing ??
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: colorScheme.onSurfaceVariant,
                  size: 14,
                ),
          ],
        ),
      ),
    );
  }
}

class LogoutButton extends StatelessWidget {
  final VoidCallback onTap;

  const LogoutButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.20)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent, size: 20),
            SizedBox(width: 9),
            Text(
              'Logout',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CustomDivider extends StatelessWidget {
  const CustomDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      height: 1,
      color: Theme.of(context).colorScheme.outline,
    );
  }
}

class LogoutDialog extends StatelessWidget {
  const LogoutDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.8),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.45 : 0.12,
              ),
              blurRadius: 30,
              offset: const Offset(0, 15),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 64,
              width: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                border: Border.all(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.25),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF3B30).withValues(alpha: 0.20),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFFF453A),
                size: 28,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Logout',
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                'Are you sure you want to log out? You will need to sign back in to access your profile.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.onSurface,
                        side: BorderSide(
                          color: colorScheme.outline.withValues(alpha: 0.9),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                        EodController.instance.resetReports(defaultReports: []);
                        if (!context.mounted) return;
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginPage()),
                          (_) => false,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF453A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Logout',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
