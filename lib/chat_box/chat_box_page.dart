import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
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
  bool _isSending = false;
  String _employeeId = '';
  String _employeeName = '';

  User? get _currentUser =>
      Firebase.apps.isNotEmpty ? FirebaseAuth.instance.currentUser : null;
  String get _currentUserId => _currentUser?.uid ?? 'guest_user';

  @override
  void initState() {
    super.initState();
    _initEmployee();
  }

  Future<void> _initEmployee() async {
    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    final empName = await AttendanceService.instance.resolveCurrentEmployeeName();
    if (mounted) {
      setState(() {
        _employeeId = empId;
        _employeeName = empName;
      });
    }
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

  Future<void> _handleSendMessage([String? overrideText]) async {
    final String text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty || _isSending) return;

    final String messageId = 'msg_${DateTime.now().millisecondsSinceEpoch}';
    final senderName = _employeeName.isNotEmpty
        ? _employeeName
        : (_currentUser?.displayName ?? _currentUser?.email ?? 'Employee');

    final userMessage = ChatMessage(
      id: messageId,
      text: text,
      senderId: _currentUserId,
      senderName: senderName,
      timestamp: DateTime.now(),
      isMe: true,
      status: MessageStatus.sent,
    );

    setState(() {
      _textController.clear();
      _isSending = true;
    });

    _scrollToBottom();

    // Persist to Firestore if user is authenticated
    if (Firebase.apps.isNotEmpty && _currentUser != null) {
      try {
        final chatDocRef = FirebaseFirestore.instance
            .collection('chats')
            .doc(_currentUser!.uid);

        final msgDocRef = chatDocRef
            .collection('messages')
            .doc(messageId);

        await msgDocRef.set(userMessage.toMap());

        // Update parent chat document for Admin Panel chat list
        await chatDocRef.set({
          'lastMessage': text,
          'lastSender': senderName,
          'employeeId': _employeeId,
          'employeeName': senderName,
          'uid': _currentUser!.uid,
          'userId': _currentUser!.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[ChatBox] Firestore save error: $e');
      }
    }

    if (mounted) {
      setState(() {
        _isSending = false;
      });
      _scrollToBottom();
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
            child: (_currentUser == null || Firebase.apps.isEmpty)
                ? _buildWelcomeList()
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('chats')
                        .doc(_currentUser!.uid)
                        .collection('messages')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return Center(
                          child: CircularProgressIndicator(color: AppColors.primary),
                        );
                      }

                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Failed to load messages: ${snapshot.error}',
                            style: TextStyle(color: appColors.textSecondary),
                          ),
                        );
                      }

                      final docs = snapshot.data?.docs ?? [];
                      if (docs.isEmpty) {
                        return _buildWelcomeList();
                      }

                      final messages = docs.map((doc) {
                        return ChatMessage.fromMap(
                          doc.data(),
                          doc.id,
                          _currentUserId,
                        );
                      }).toList();

                      // Sort ascending by timestamp
                      messages.sort((a, b) => a.timestamp.compareTo(b.timestamp));

                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _scrollToBottom();
                      });

                      return ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[index];
                          return ChatBubble(message: message);
                        },
                      );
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

  Widget _buildWelcomeList() {
    final welcomeMessage = ChatMessage(
      id: 'msg_welcome',
      text:
          'Hello ${_employeeName.isNotEmpty ? _employeeName : "there"}! Welcome to DotShot Team Chat. Send a message to connect directly with the Admin Team.',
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
