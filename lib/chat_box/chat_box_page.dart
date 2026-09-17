import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'models/chat_message.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_input_bar.dart';
import 'widgets/chat_quick_replies.dart';

export 'models/chat_message.dart';
export 'widgets/chat_bubble.dart';
export 'widgets/chat_input_bar.dart';
export 'widgets/chat_quick_replies.dart';

class ChatBoxPage extends StatefulWidget {
  const ChatBoxPage({super.key});

  @override
  State<ChatBoxPage> createState() => _ChatBoxPageState();
}

class _ChatBoxPageState extends State<ChatBoxPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isSending = false;

  User? get _currentUser =>
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
  String get _currentUserId => _currentUser?.uid ?? 'guest_user';
  String get _currentUserName =>
      _currentUser?.displayName ?? _currentUser?.email ?? 'User';

  @override
  void initState() {
    super.initState();
    _initDefaultMessages();
  }

  void _initDefaultMessages() {
    _messages.addAll([
      ChatMessage(
        id: 'msg_welcome',
        text:
            'Hello $_currentUserName! Welcome to DotShot Team Chat. How can we help you today with your attendance, leaves, or daily tasks?',
        senderId: 'support_bot',
        senderName: 'DotShot Support',
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
        isMe: false,
        status: MessageStatus.read,
      ),
    ]);
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleSendMessage([String? overrideText]) {
    final String text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty || _isSending) return;

    final String messageId =
        'msg_${DateTime.now().millisecondsSinceEpoch}';

    final userMessage = ChatMessage(
      id: messageId,
      text: text,
      senderId: _currentUserId,
      senderName: _currentUserName,
      timestamp: DateTime.now(),
      isMe: true,
      status: MessageStatus.sent,
    );

    setState(() {
      _messages.add(userMessage);
      _textController.clear();
      _isSending = true;
    });

    _scrollToBottom();

    // Persist to Firestore if user is authenticated (graceful error handling)
    if (Firebase.apps.isNotEmpty && _currentUser != null) {
      FirebaseFirestore.instance
          .collection('chats')
          .doc(_currentUser!.uid)
          .collection('messages')
          .doc(messageId)
          .set(userMessage.toMap())
          .catchError((e) {
        debugPrint('[ChatBox] Firestore save error: $e');
      });
    }

    // Smart assistant response simulation
    Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      final responseText = _generateAssistantReply(text);
      final replyMessage = ChatMessage(
        id: 'reply_${DateTime.now().millisecondsSinceEpoch}',
        text: responseText,
        senderId: 'support_bot',
        senderName: 'DotShot Support',
        timestamp: DateTime.now(),
        isMe: false,
        status: MessageStatus.read,
      );

      setState(() {
        _messages.add(replyMessage);
        _isSending = false;
      });

      _scrollToBottom();
    });
  }

  String _generateAssistantReply(String query) {
    final lower = query.toLowerCase();
    if (lower.contains('attendance') || lower.contains('punch')) {
      return 'You can record your daily check-in and check-out via the Home tab using Face Biometrics. If you missed a punch, you can request regularisation from the Calendar page.';
    } else if (lower.contains('leave')) {
      return 'To apply for leave, navigate to the Calendar tab, select your desired date, and submit a Leave Request with a reason.';
    } else if (lower.contains('wfh')) {
      return 'Work From Home requests can be submitted via the Leave Request form by choosing the "Work From Home" type.';
    } else if (lower.contains('hello') || lower.contains('hi')) {
      return 'Hello! 👋 DotShot Support is here to help. Feel free to ask about your attendance records, leaves, or shift timings.';
    } else if (lower.contains('hr')) {
      return 'Our HR team has been notified of your inquiry and will reach out to you shortly.';
    }
    return 'Thank you for your message! Our team has received your query and will assist you promptly.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = context.appColors;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor:
            theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: appColors.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: appColors.border, width: 1),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: colorScheme.onSurface,
                    size: 17,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Channel Avatar with Online Green Badge
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.orange, AppColors.orangeLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.forum_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.scaffoldBackgroundColor,
                        width: 1.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),

            // Title & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Chat Box',
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Team Online • Instant support',
                        style: TextStyle(
                          color: appColors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.5),
          child: Divider(
            color: colorScheme.outline,
            height: 1.5,
            thickness: 1.5,
          ),
        ),
      ),
      body: Column(
        children: [
          // Messages List
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                return ChatBubble(message: message);
              },
            ),
          ),

          // Quick Prompt Replies
          ChatQuickReplies(
            onSelectPrompt: (prompt) {
              _handleSendMessage(prompt);
            },
          ),
          const SizedBox(height: 8),

          // Bottom Input Bar
          ChatInputBar(
            controller: _textController,
            isSending: _isSending,
            onSend: _handleSendMessage,
          ),
        ],
      ),
    );
  }
}
