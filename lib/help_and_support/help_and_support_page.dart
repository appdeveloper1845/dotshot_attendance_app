import 'package:flutter/material.dart';
import '../core/core.dart';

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

  void _handleSubmitTicket() {
    if (_messageController.text.trim().isNotEmpty) {
      _messageController.clear();
      UIHelpers.showSuccessSnackBar(context, 'Support ticket submitted successfully!');
    } else {
      UIHelpers.showErrorSnackBar(context, 'Please enter your query first.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: const CustomAppBar(title: 'Help & Support'),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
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
                      subtitle: '+91 1800-123-456',
                      onTap: () {
                        UIHelpers.showSuccessSnackBar(context, 'Calling support helpline...');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ContactOptionCard(
                      icon: Icons.email_outlined,
                      title: 'Email Us',
                      subtitle: 'support@dotshot.com',
                      onTap: () {
                        UIHelpers.showSuccessSnackBar(context, 'Opening email to support@dotshot.com');
                      },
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
    );
  }
}

class ContactOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const ContactOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      borderRadius: 18,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: context.appColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(color: context.appColors.textSecondary, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class FaqTile extends StatefulWidget {
  final String question;
  final String answer;

  const FaqTile({super.key, required this.question, required this.answer});

  @override
  State<FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<FaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.appColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.appColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.question,
                    style: TextStyle(
                      color: context.appColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: context.appColors.textSecondary,
                  size: 20,
                ),
              ],
            ),
            if (_expanded) ...[
              const SizedBox(height: 8),
              Text(
                widget.answer,
                style: TextStyle(
                  color: context.appColors.textSecondary,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
