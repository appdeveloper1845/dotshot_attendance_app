import 'package:flutter/material.dart';

import '../core/core.dart';
import 'widgets/policy_header_card.dart';
import 'widgets/policy_section.dart';

export 'widgets/policy_header_card.dart';
export 'widgets/policy_section.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: const CustomAppBar(title: 'Privacy Policy'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.delayed(const Duration(milliseconds: 400));
          },
          color: AppColors.primary,
          backgroundColor: Theme.of(context).cardColor,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.all(AppConstants.horizontalPadding),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card
              const PolicyHeaderCard(),
              const SizedBox(height: 24),

              // Policy Content Sections
              const PolicySection(
                title: '1. Information We Collect',
                content:
                    'To provide seamless biometric attendance tracking, we collect personal details including your name, employee ID, contact information, profile photos, precise location data during check-ins, and facial vector embeddings used for identity verification.',
              ),
              const PolicySection(
                title: '2. Biometric Data Processing',
                content:
                    'Facial scans processed during check-in/check-out are converted on your device into mathematical vector embeddings (not raw face photos). Vector embeddings are transmitted over TLS and stored in Firebase Firestore linked to your account for attendance verification.',
              ),
              const PolicySection(
                title: '3. Use of Location Services',
                content:
                    'Geofencing features require active access to location services only when performing attendance punches. We do not track your location in the background when the app is closed or unused.',
              ),
              const PolicySection(
                title: '4. Data Sharing & Protection',
                content:
                    'Your attendance records and profile information are shared exclusively with your designated employer organization. We never sell or share your personal data with third-party advertisers.',
              ),
              const PolicySection(
                title: '5. Security Standards',
                content:
                    'All network transmissions between the mobile app and Firebase servers are protected using TLS encryption. Access to user profiles, attendance records, and biometric templates is governed by Firebase Authentication and Firestore security controls.',
              ),
              const PolicySection(
                title: '6. User Rights & Data Erasure',
                content:
                    'You reserve the right to review your registered profile details and request updates or deletion of biometric templates through your organization\'s administrative HR portal.',
              ),
              const SizedBox(height: 10),

              // Bottom Contact Banner
              AppCard(
                borderRadius: 16,
                backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                border: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Have questions about your data? Contact privacy@dotshot.com',
                        style: TextStyle(
                          color: context.appColors.textPrimary,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
  );
}
}
