import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dot_shot_digital_attendance/common_widget/app_date_scroll_picker.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/edit_profile/widgets/profile_form_fields.dart';
import 'package:dot_shot_digital_attendance/profile/models/user_profile_data.dart';
import 'package:dot_shot_digital_attendance/profile/widgets/personal_details_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserProfileData Birthday Model Tests', () {
    test('parses birthday from Timestamp correctly', () {
      final sampleTimestamp = Timestamp.fromDate(DateTime(1998, 10, 24));
      final profile = UserProfileData.fromFirestore({
        'Username': 'Vikas Patel',
        'birthday': sampleTimestamp,
      }, null);

      expect(profile.birthday, '24/10/1998');
    });

    test('parses birthday from alternative case key Birthday or dateOfBirth', () {
      final profileAlt1 = UserProfileData.fromFirestore({
        'Username': 'Vikas Patel',
        'Birthday': Timestamp.fromDate(DateTime(2000, 1, 15)),
      }, null);
      expect(profileAlt1.birthday, '15/01/2000');

      final profileAlt2 = UserProfileData.fromFirestore({
        'Username': 'Vikas Patel',
        'dateOfBirth': Timestamp.fromDate(DateTime(1995, 5, 5)),
      }, null);
      expect(profileAlt2.birthday, '05/05/1995');
    });

    test('defaults to N/A when birthday is not present in data', () {
      final profile = UserProfileData.fromFirestore({
        'Username': 'Vikas Patel',
      }, null);

      expect(profile.birthday, 'N/A');
    });

    test('placeholder contains default birthday', () {
      final placeholder = UserProfileData.placeholder();
      expect(placeholder.birthday, isNotEmpty);
      expect(placeholder.birthday, isNot('N/A'));
    });
  });

  group('PersonalDetailsCard Birthday Widget Tests', () {
    testWidgets('renders Birthday row when birthday is provided',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: PersonalDetailsCard(
              phone: '+91 9876543210',
              department: 'Development',
              joiningDate: '01/01/2026',
              birthday: '24/10/1998',
            ),
          ),
        ),
      );

      expect(find.text('Birthday'), findsOneWidget);
      expect(find.text('24/10/1998'), findsOneWidget);
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
    });

    testWidgets('does not render Birthday row when birthday is N/A or null',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: PersonalDetailsCard(
              phone: '+91 9876543210',
              department: 'Development',
              joiningDate: '01/01/2026',
              birthday: 'N/A',
            ),
          ),
        ),
      );

      expect(find.text('Birthday'), findsNothing);
    });
  });

  group('ProfileBirthdayField One-Time Lock Widget Tests', () {
    testWidgets('locked state shows lock icon and does not fire onTap',
        (WidgetTester tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ProfileBirthdayField(
              birthday: DateTime(1998, 10, 24),
              isLocked: true,
              onTap: () {
                tapped = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('Birthday'), findsNWidgets(2));
      expect(find.text('24/10/1998'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(find.text('One-Time Set'), findsNothing);

      await tester.tap(find.text('24/10/1998'));
      await tester.pump();
      expect(tapped, isFalse);
    });

    testWidgets('unlocked state shows One-Time Set badge and fires onTap',
        (WidgetTester tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ProfileBirthdayField(
              birthday: null,
              isLocked: false,
              onTap: () {
                tapped = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('Birthday'), findsNWidgets(2));
      expect(find.text('Select your birthday'), findsOneWidget);
      expect(find.text('One-Time Set'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);

      await tester.tap(find.text('Select your birthday'));
      await tester.pump();
      expect(tapped, isTrue);
    });
  });

  group('AppDateScrollPicker Widget Tests', () {
    testWidgets('tapping opens scroller bottom sheet and confirms date',
        (WidgetTester tester) async {
      DateTime? selected;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selected = await showAppDateScrollPicker(
                    context,
                    initialDate: DateTime(1998, 10, 24),
                    title: 'Select Birthday',
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      expect(find.text('Select Birthday'), findsOneWidget);
      expect(find.text('Confirm Birthday'), findsOneWidget);

      await tester.tap(find.text('Confirm Birthday'));
      await tester.pumpAndSettle();

      expect(selected, isNotNull);
      expect(selected!.year, 1998);
      expect(selected!.month, 10);
      expect(selected!.day, 24);
    });
  });
}
