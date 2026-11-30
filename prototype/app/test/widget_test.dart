import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:speaking_practice_prototype/data/mock_repository.dart';
import 'package:speaking_practice_prototype/features/authentication/animations/mascot_animation.dart';
import 'package:speaking_practice_prototype/features/authentication/widgets/mascot_widget.dart';
import 'package:speaking_practice_prototype/main.dart';

void main() {
  testWidgets('WeeSay app starts at LoginScreen', (WidgetTester tester) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );

    expect(find.text('WeeSay'), findsOneWidget);
    expect(find.text('Welcome back!'), findsOneWidget);
    expect(find.text('Continue your English journey.'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Mascot tracks focus and peeks when password is shown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.tap(find.byType(TextFormField).first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<WeeSayMascotHead>(find.byType(WeeSayMascotHead)).expression,
      MascotExpression.looking,
    );

    await tester.tap(find.byType(TextFormField).last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<WeeSayMascotHead>(find.byType(WeeSayMascotHead)).expression,
      MascotExpression.password,
    );

    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WeeSayMascotHead>(find.byType(WeeSayMascotHead)).expression,
      MascotExpression.peeking,
    );
  });

  testWidgets('Invalid email shows validation message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );

    await tester.enterText(find.byType(TextFormField).first, 'invalid');
    await tester.tap(find.text('Log In'));
    await tester.pump();

    expect(
      find.text('That does not look like a valid email.'),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1500));
  });

  testWidgets('Navigates from Login to Register and validates confirm password', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Start your English journey.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(4));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ha Anh Quan');
    await tester.enterText(fields.at(1), 'quan@gmail.com');
    await tester.enterText(fields.at(2), '123456');
    await tester.enterText(fields.at(3), '654321');

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Register'));
    await tester.tap(find.widgetWithText(FilledButton, 'Register'));
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back!'), findsOneWidget);
  });

  testWidgets('LoginScreen renders without overflow on compact 320x568 screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      SpeakingPracticeApp(repository: MockRepository()),
    );
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('Welcome back!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
