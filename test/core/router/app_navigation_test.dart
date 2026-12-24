import 'package:cg_net_mobile/core/router/app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _PushCounter extends NavigatorObserver {
  int pushCount = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushCount++;
    super.didPush(route, previousRoute);
  }
}

void main() {
  test('blocks the same destination inside the debounce window', () {
    var now = DateTime(2026, 1, 1, 12);
    final guard = NavigationGuard(
      window: const Duration(milliseconds: 600),
      now: () => now,
    );

    expect(guard.allow('/profile/edit'), isTrue);
    now = now.add(const Duration(milliseconds: 250));
    expect(guard.allow('/profile/edit'), isFalse);
  });

  test('allows different destinations and navigation after the window', () {
    var now = DateTime(2026, 1, 1, 12);
    final guard = NavigationGuard(
      window: const Duration(milliseconds: 600),
      now: () => now,
    );

    expect(guard.allow('/profile/edit'), isTrue);
    expect(guard.allow('/profile/about'), isTrue);
    now = now.add(const Duration(milliseconds: 700));
    expect(guard.allow('/profile/about'), isTrue);
  });

  testWidgets('double tap pushes the destination only once', (tester) async {
    final observer = _PushCounter();
    final router = GoRouter(
      observers: <NavigatorObserver>[observer],
      initialLocation: '/',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () {
                context.pushNamedSafe('widgetDetail');
                context.pushNamedSafe('widgetDetail');
              },
              child: const Text('open'),
            ),
          ),
        ),
        GoRoute(
          name: 'widgetDetail',
          path: '/widget-detail',
          builder: (context, state) => const Scaffold(body: Text('detail')),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('detail'), findsOneWidget);
    expect(observer.pushCount, 2);
  });
}
