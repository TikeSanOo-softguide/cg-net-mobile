import 'package:cg_net_mobile/components/app_input/app_input.dart';
import 'package:cg_net_mobile/components/form_keyboard_dismiss/form_keyboard_dismiss.dart';
import 'package:cg_net_mobile/core/theme/app_theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a scroll keeps focus and an empty tap clears it', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final focus = FocusNode();
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: FormKeyboardDismiss(
          child: Scaffold(
            body: ListView(
              children: [
                TextField(focusNode: focus),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    final gesture = await tester.startGesture(const Offset(200, 320));
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await gesture.up();
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await tester.tapAt(const Offset(200, 420));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('AppInput stays focused through a scroll', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final focus = FocusNode();
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: FormKeyboardDismiss(
          child: Scaffold(
            body: ListView(
              children: [
                AppInput(focusNode: focus, label: 'New Password'),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    final gesture = await tester.startGesture(const Offset(200, 360));
    await gesture.moveBy(const Offset(0, -90));
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await gesture.up();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    debugDefaultTargetPlatformOverride = null;
  });
}
