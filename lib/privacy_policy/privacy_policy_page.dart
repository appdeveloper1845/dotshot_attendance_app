import 'package:flutter/material.dart';
import '../core/core.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: const CustomAppBar(title: 'Privacy Policy'),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(AppConstants.horizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card
              AppCard(
                borderRadius: 20,
                child: Row(
                  children: [
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.shield_outlined,
                        color: AppColors.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Data Security & Privacy',
                            style: TextStyle(
                              color: context.appColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Last updated: January 2026',
                            style: TextStyle(
                              color: context.appColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
                    'Facial scans processed during check-in/check-out are transformed into encrypted mathematical vector embeddings. Raw biometric photos are not permanently stored on third-party public servers without your corporate encryption standard.',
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
                    'All transmissions between the mobile app and servers are secured using industry-standard TLS encryption. Biometric vector data is stored using secure server-side encryption hashes.',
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
    );
  }
}

class PolicySection extends StatelessWidget {
  final String title;
  final String content;

  const PolicySection({super.key, required this.title, required this.content});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.appColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(
              color: context.appColors.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
