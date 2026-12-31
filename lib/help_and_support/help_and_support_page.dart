import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/core.dart';
import 'widgets/contact_option_card.dart';
import 'widgets/faq_tile.dart';

export 'widgets/contact_option_card.dart';
export 'widgets/faq_tile.dart';

class HelpAndSupportPage extends StatefulWidget {
  const HelpAndSupportPage({super.key});

  @override
  State<HelpAndSupportPage> createState() => _HelpAndSupportPageState();
}

class _HelpAndSupportPageState extends State<HelpAndSupportPage> {
  final TextEditingController _messageController = TextEditingController();

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _launchContactUri(String uriString, String errorMessage) async {
    try {
      final launched = await launchUrl(
        Uri.parse(uriString),
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        UIHelpers.showErrorSnackBar(context, errorMessage);
      }
    } catch (_) {
      if (mounted) {
        UIHelpers.showErrorSnackBar(context, errorMessage);
      }
    }
  }

  void _handleSubmitTicket() {
    if (_messageController.text.trim().isNotEmpty) {
      _messageController.clear();
      UIHelpers.showSuccessSnackBar(
        context,
        'Support ticket submitted successfully!',
      );
    } else {
      UIHelpers.showErrorSnackBar(context, 'Please enter your query first.');
    }
  }

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: const CustomAppBar(title: 'Help & Support'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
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
              // Contact Cards Options
              const SectionHeader(title: 'Contact Us Directly'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ContactOptionCard(
                      icon: Icons.headset_mic_rounded,
                      title: 'Support Call',
                      subtitle: '+91 9201423898',
                      onTap: () => _launchContactUri(
                        'tel:+919201423898',
                        'Unable to open dialer on this device.',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ContactOptionCard(
                      icon: Icons.email_outlined,
                      title: 'Email Us',
                      subtitle: 'info@dotshot.com',
                      onTap: () => _launchContactUri(
                        'mailto:info@dotshot.com?subject=DotShot%20Attendance%20Support',
                        'Unable to open email app on this device.',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const SectionHeader(title: 'Frequently Asked Questions'),
              const SizedBox(height: 12),
              const FaqTile(
                question: 'How to correct a missed check-in?',
                answer:
                    'You can raise an attendance regularisation request from the home dashboard or contact your HR manager directly.',
              ),
              const FaqTile(
                question: 'Face recognition is failing, what to do?',
                answer:
                    'Ensure proper lighting on your face and clean the front camera. If issues persist, re-register your face profile.',
              ),
              const FaqTile(
                question: 'How to apply for leave?',
                answer:
                    'Navigate to the Leave section on your navigation bar, select leave type, date range, and submit for approval.',
              ),
              const SizedBox(height: 28),

              // Send Message Form
              const SectionHeader(title: 'Send us a Query'),
              const SizedBox(height: 12),
              AppCard(
                borderRadius: 20,
                child: TextField(
                  controller: _messageController,
                  maxLines: 4,
                  cursorColor: AppColors.primary,
                  style: TextStyle(
                    color: context.appColors.textPrimary,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Type your issue or query here...',
                    hintStyle: TextStyle(
                      color: context.appColors.textMuted,
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              AppButton(
                onPressed: _handleSubmitTicket,
                text: 'Submit Ticket',
                height: 48,
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    ),
  );
}
}
