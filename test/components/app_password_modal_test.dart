import 'package:cg_net_mobile/components/app_dialog/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('password modal closes only from the close button',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  showAppPasswordModal(
                    context,
                    title: 'Password',
                    body: 'Enter the 6-digit password.',
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final dialog = tester.widget<Dialog>(find.byType(Dialog));
    final shape = dialog.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(8));
    expect(tester.widget<Text>(find.text('Password')).style?.fontSize, 16);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('Password'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Password'), findsNothing);
  });

  testWidgets('backspace on an empty box deletes the previous digit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  showAppPasswordModal(
                    context,
                    title: 'Password',
                    body: 'Enter the 6-digit password.',
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1');
    await tester.pump();
    await tester.enterText(fields.at(1), '2');
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(tester.widget<TextField>(fields.at(0)).controller?.text, '1');
    expect(tester.widget<TextField>(fields.at(1)).controller?.text, isEmpty);
  });

  testWidgets('returns the password when all 6 digits are entered', (
    tester,
  ) async {
    String? password;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  password = await showAppPasswordModal(
                    context,
                    title: 'Password',
                    body: 'Enter the 6-digit password.',
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await tester.enterText(fields.at(i), '${i + 1}');
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(password, '123456');
    expect(find.text('Password'), findsNothing);
  });

  testWidgets('expanded password modal is taller and shows a title', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  showAppPasswordModal(
                    context,
                    title: 'Deactivate Account',
                    subtitle: 'Deactivate this account?',
                    body: 'Enter your current password',
                    expanded: true,
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Deactivate Account'), findsOneWidget);
    expect(find.text('Deactivate this account?'), findsOneWidget);
    expect(find.text('Enter your current password'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.text('Deactivate this account?'))
          .style
          ?.fontSize,
      12,
    );
    expect(tester.getSize(find.byType(Dialog)).height, greaterThan(160));
    expect(
      tester.widget<Text>(find.text('Deactivate Account')).style?.fontSize,
      16,
    );
    expect(
      tester.widget<Text>(find.text('Deactivate Account')).style?.fontWeight,
      FontWeight.w500,
    );
  });
}
