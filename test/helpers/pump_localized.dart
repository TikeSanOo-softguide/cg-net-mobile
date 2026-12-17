import 'package:flutter_test/flutter_test.dart';

/// EasyLocalization loads JSON with a real Future. [WidgetTester.pumpAndSettle]
/// does not wait for that work, so the first frames are MaterialApp's empty
/// [SizedBox]. Pump until [finder] is in the tree.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxTries = 50,
}) async {
  for (var i = 0; i < maxTries; i++) {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
}
