import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'controllers/chat_controller.dart';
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
  late final ChatController _chat;
  Worker? _messagesWorker;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _chat = Get.isRegistered<ChatController>()
        ? Get.find<ChatController>()
        : Get.put<ChatController>(ChatController());
    _messagesWorker = ever<List<ChatMessage>>(_chat.messages, (items) {
      if (items.length != _lastMessageCount) {
        final shouldScroll = items.length > _lastMessageCount;
        _lastMessageCount = items.length;
        if (shouldScroll) {
          _scrollToBottom();
        }
      }
    });
    _chat.initChatSync();
  }

  @override
  void dispose() {
    _messagesWorker?.dispose();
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

  Future<void> _handleSendMessage([String? overrideText]) async {
    final String text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty || _chat.isSending.value) return;

    if (overrideText == null) {
      _textController.clear();
    }

    final result = await _chat.sendMessage(text);
    if (!mounted) return;

    if (result.success) {
      _scrollToBottom();
    } else if (result.errorMessage != null &&
        result.errorMessage != 'Session changed.') {
      if (overrideText == null && _textController.text.isEmpty) {
        _textController.text = text;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage!),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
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
        surfaceTintColor: Colors.transparent,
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
            const SizedBox(width: 8),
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
                        'Admin & Team Support',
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
          // Messages List with real-time Firestore stream
          Expanded(
            child: Obx(() {
              final isLoading = _chat.isLoading.value;
              final error = _chat.errorMessage.value;
              final messages = _chat.messages;
              final empName = _chat.employeeName.value;

              if (isLoading && messages.isEmpty) {
                return Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              if (messages.isEmpty && error != null) {
                return Center(
                  child: Text(
                    error,
                    style: TextStyle(color: appColors.textSecondary),
                  ),
                );
              }

              if (messages.isEmpty) {
                return _buildWelcomeList(empName);
              }

              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  return ChatBubble(message: message);
                },
              );
            }),
          ),

          // Quick Prompt Replies
          ChatQuickReplies(
            onSelectPrompt: (prompt) {
              _handleSendMessage(prompt);
            },
          ),
          const SizedBox(height: 8),

          // Bottom Input Bar
          Obx(
            () => ChatInputBar(
              controller: _textController,
              isSending: _chat.isSending.value,
              onSend: _handleSendMessage,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeList(String employeeName) {
    final welcomeMessage = ChatMessage(
      id: 'msg_welcome',
      text:
          'Hello ${employeeName.isNotEmpty ? employeeName : "there"}! Welcome to DotShot Team Chat. Send a message to connect directly with the Admin Team.',
      senderId: 'admin',
      senderName: 'DotShot Admin',
      timestamp: DateTime.now(),
      isMe: false,
      status: MessageStatus.read,
    );

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      children: [
        ChatBubble(message: welcomeMessage),
      ],
    );
  }
}
