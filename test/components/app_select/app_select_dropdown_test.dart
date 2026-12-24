import 'package:cg_net_mobile/components/app_select/app_select_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<AppSelectOption<String>> _options(int count) => List.generate(
      count,
      (i) => AppSelectOption(value: 'v$i', label: 'Option $i'),
    );

void main() {
  testWidgets('long option list is capped and scrollable', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: AppSelectDropdown<String>(
                options: _options(30),
                onChanged: (value) => selected = value,
              ),
            ),
          ),
        ),
      ),
    );

    final dropdown = find.byType(AppSelectDropdown<String>);
    final triggerRect = tester.getRect(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();

    final menuRect = tester.getRect(find.byType(ListView));
    expect(menuRect.height, lessThanOrEqualTo(272));
    expect(menuRect.top, greaterThanOrEqualTo(0));
    expect(menuRect.bottom, lessThanOrEqualTo(844));
    expect(menuRect.bottom, lessThanOrEqualTo(triggerRect.top));

    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Option 29'));
    await tester.pumpAndSettle();

    expect(selected, 'v29');
  });

  testWidgets('long option list stays above the keyboard', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: AppSelectDropdown<String>(
              options: _options(30),
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    final dropdown = find.byType(AppSelectDropdown<String>);
    final triggerRect = tester.getRect(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();

    final menuRect = tester.getRect(find.byType(ListView));
    expect(menuRect.height, lessThanOrEqualTo(272));
    expect(menuRect.top, greaterThanOrEqualTo(0));
    expect(menuRect.bottom, lessThanOrEqualTo(844 - 300));
    expect(menuRect.bottom, lessThanOrEqualTo(triggerRect.top));
  });

  testWidgets('selected option is scrolled into view when opening', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppSelectDropdown<String>(
              value: 'v25',
              options: _options(30),
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    final dropdown = find.byType(AppSelectDropdown<String>);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();

    final option = find.descendant(
      of: find.byType(ListView),
      matching: find.text('Option 25'),
    );
    expect(option, findsOneWidget);
    expect(tester.getRect(option).bottom, lessThanOrEqualTo(844));
  });
}
