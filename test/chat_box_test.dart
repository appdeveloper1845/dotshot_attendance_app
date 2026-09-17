import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/chat_box/chat_box_page.dart';
import 'package:dot_shot_digital_attendance/profile/profile_page.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrapWithTheme(Widget child) {
    return ThemeScope(
      notifier: ThemeController.instance,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        home: child,
      ),
    );
  }

  group('ChatMessage Model Tests', () {
    test('Serializes to and from Map accurately', () {
      final now = DateTime(2026, 9, 17, 10, 30);
      final msg = ChatMessage(
        id: 'msg_101',
        text: 'Hello team, requesting leave',
        senderId: 'user_1',
        senderName: 'John Doe',
        timestamp: now,
        isMe: true,
        status: MessageStatus.sent,
      );

      final map = msg.toMap();
      expect(map['text'], 'Hello team, requesting leave');
      expect(map['senderId'], 'user_1');
      expect(map['senderName'], 'John Doe');
      expect(map['status'], 'sent');

      final restored = ChatMessage.fromMap(map, 'msg_101', 'user_1');
      expect(restored.id, 'msg_101');
      expect(restored.text, 'Hello team, requesting leave');
      expect(restored.isMe, isTrue);
      expect(restored.status, MessageStatus.sent);

      final notMe = ChatMessage.fromMap(map, 'msg_101', 'user_other');
      expect(notMe.isMe, isFalse);
    });

    test('copyWith works properly', () {
      final msg = ChatMessage(
        id: '1',
        text: 'Initial',
        senderId: 'u1',
        senderName: 'User',
        timestamp: DateTime.now(),
        isMe: true,
        status: MessageStatus.sending,
      );

      final updated = msg.copyWith(
        text: 'Updated',
        status: MessageStatus.read,
      );

      expect(updated.text, 'Updated');
      expect(updated.status, MessageStatus.read);
      expect(updated.id, '1');
    });
  });

  group('ChatBubble Widget Tests', () {
    testWidgets('Renders sent message (isMe = true)', (tester) async {
      final msg = ChatMessage(
        id: 'bubble_1',
        text: 'My message to the team',
        senderId: 'user_me',
        senderName: 'Me',
        timestamp: DateTime.now(),
        isMe: true,
        status: MessageStatus.read,
      );

      await tester.pumpWidget(wrapWithTheme(
        Scaffold(body: ChatBubble(message: msg)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('My message to the team'), findsOneWidget);
      expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
    });

    testWidgets('Renders received message (isMe = false) with sender name', (tester) async {
      final msg = ChatMessage(
        id: 'bubble_2',
        text: 'How can I help you today?',
        senderId: 'support_bot',
        senderName: 'DotShot Support',
        timestamp: DateTime.now(),
        isMe: false,
        status: MessageStatus.read,
      );

      await tester.pumpWidget(wrapWithTheme(
        Scaffold(body: ChatBubble(message: msg)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('How can I help you today?'), findsOneWidget);
      expect(find.text('DotShot Support'), findsOneWidget);
    });
  });

  group('ChatQuickReplies Widget Tests', () {
    testWidgets('Renders quick reply options and fires callback on tap', (tester) async {
      String? selectedPrompt;
      await tester.pumpWidget(wrapWithTheme(
        Scaffold(
          body: ChatQuickReplies(
            onSelectPrompt: (prompt) {
              selectedPrompt = prompt;
            },
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Attendance query 📋'), findsOneWidget);
      expect(find.text('Leave balance 🏖️'), findsOneWidget);

      await tester.tap(find.text('Attendance query 📋'));
      await tester.pumpAndSettle();

      expect(selectedPrompt, 'Attendance query 📋');
    });
  });

  group('ChatInputBar Widget Tests', () {
    testWidgets('Submits message when send button tapped', (tester) async {
      final controller = TextEditingController(text: 'Testing input message');
      bool sent = false;

      await tester.pumpWidget(wrapWithTheme(
        Scaffold(
          body: ChatInputBar(
            controller: controller,
            isSending: false,
            onSend: () {
              sent = true;
            },
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Testing input message'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      expect(sent, isTrue);
    });
  });

  group('ChatBoxPage Integration Tests', () {
    testWidgets('Loads ChatBoxPage with welcome message and input bar', (tester) async {
      await tester.pumpWidget(wrapWithTheme(const ChatBoxPage()));
      await tester.pumpAndSettle();

      expect(find.text('Chat Box'), findsOneWidget);
      expect(find.text('Team Online • Instant support'), findsOneWidget);
      expect(find.textContaining('Welcome to DotShot Team Chat'), findsOneWidget);
      expect(find.byType(ChatInputBar), findsOneWidget);
      expect(find.byType(ChatQuickReplies), findsOneWidget);
    });

    testWidgets('Tapping quick reply sends user message and triggers response', (tester) async {
      await tester.pumpWidget(wrapWithTheme(const ChatBoxPage()));
      await tester.pumpAndSettle();

      // Tap 'Leave balance 🏖️'
      await tester.tap(find.text('Leave balance 🏖️'));
      await tester.pump();

      // Verify the user's message is visible in bubble
      expect(
        find.descendant(
          of: find.byType(ChatBubble),
          matching: find.text('Leave balance 🏖️'),
        ),
        findsOneWidget,
      );

      // Wait for the simulated assistant reply timer (650ms)
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      // Verify assistant reply appeared
      expect(find.textContaining('navigate to the Calendar tab'), findsOneWidget);
    });
  });

  group('ProfilePage Chat Box Integration Tests', () {
    testWidgets('Chat Box SettingTile is rendered in ProfilePage', (tester) async {
      await tester.pumpWidget(wrapWithTheme(const ProfilePage()));
      await tester.pump();

      expect(find.text('Chat Box'), findsOneWidget);
      expect(find.text('Connect with team & support'), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsOneWidget);
    });
  });
}
