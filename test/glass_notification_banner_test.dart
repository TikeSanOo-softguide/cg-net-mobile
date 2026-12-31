import 'package:cg_net_mobile/components/glass_notification_banner/glass_notification_banner.dart';
import 'package:cg_net_mobile/core/push/in_app_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ProviderContainer> pumpHost(
    WidgetTester tester, {
    required ValueChanged<InAppNotice> onTap,
    TargetPlatform platform = TargetPlatform.android,
    ThemeData? theme,
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: (theme ?? ThemeData(useMaterial3: true)).copyWith(
            platform: platform,
          ),
          home: GlassNotificationHost(
            onTap: onTap,
            child: const Scaffold(body: SizedBox.expand()),
          ),
        ),
      ),
    );
    return container;
  }

  InAppNotice notice(
    String id, {
    String? actionType,
    String body = 'Double data this weekend',
  }) =>
      InAppNotice(
        id: id,
        title: 'New promotion',
        body: body,
        receivedAt: DateTime(2026, 10, 2, 17, 5),
        actionType: actionType,
      );

  testWidgets('shows the notice and opens it on tap', (tester) async {
    var taps = 0;
    final container = await pumpHost(tester, onTap: (_) => taps++);

    container.read(inAppNoticeProvider.notifier).state = notice('1');
    await tester.pumpAndSettle();

    expect(find.text('New promotion'), findsOneWidget);
    expect(find.text('Double data this weekend'), findsOneWidget);

    await tester.tap(find.text('New promotion'));
    await tester.pumpAndSettle();

    expect(taps, 1);
    expect(find.text('New promotion'), findsNothing);
  });

  testWidgets('hides itself after the display time', (tester) async {
    final container = await pumpHost(tester, onTap: (_) {});

    container.read(inAppNoticeProvider.notifier).state = notice('2');
    await tester.pumpAndSettle();
    expect(find.text('New promotion'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('New promotion'), findsNothing);
    expect(container.read(inAppNoticeProvider), isNull);
  });

  testWidgets('uses the 40x40 rounded-square CG-NET logo', (tester) async {
    final container = await pumpHost(
      tester,
      onTap: (_) {},
      platform: TargetPlatform.iOS,
    );
    container.read(inAppNoticeProvider.notifier).state = notice('logo');
    await tester.pumpAndSettle();

    final clip = tester.widget<ClipRRect>(
      find.byKey(const Key('notification_banner_logo')),
    );
    expect(clip.borderRadius, BorderRadius.circular(12));

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.width, 40);
    expect(image.height, 40);
    expect(image.fit, BoxFit.contain);
  });

  testWidgets('iOS banner uses liquid glass blur', (tester) async {
    final container = await pumpHost(
      tester,
      onTap: (_) {},
      platform: TargetPlatform.iOS,
    );
    container.read(inAppNoticeProvider.notifier).state = notice('ios');
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('Android banner shows the compact notification header', (
    tester,
  ) async {
    final container = await pumpHost(tester, onTap: (_) {});
    container.read(inAppNoticeProvider.notifier).state = notice('android-header');
    await tester.pumpAndSettle();

    final logo = tester.widget<ClipRRect>(
      find.byKey(const Key('notification_banner_logo')),
    );
    final statusIcon = tester.widget<ClipRRect>(
      find.byKey(const Key('notification_banner_status_icon')),
    );
    expect(logo.borderRadius, BorderRadius.circular(4));
    expect(statusIcon.borderRadius, BorderRadius.circular(4));

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images.map((image) => image.width), [18, 16]);
    expect(find.text('CG-NET'), findsOneWidget);
    expect(find.text('New promotion'), findsOneWidget);
    expect(find.text('Double data this weekend'), findsOneWidget);
    expect(find.text('2026-10-02'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Android banner uses Material 3 without glass blur',
      (tester) async {
    final container = await pumpHost(
      tester,
      onTap: (_) {},
      platform: TargetPlatform.android,
    );
    container.read(inAppNoticeProvider.notifier).state = notice('android');
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsNothing);
    expect(
      tester
          .widgetList<Material>(find.byType(Material))
          .any((material) => material.elevation == 2),
      isTrue,
    );
  });

  testWidgets('ellipsizes long messages without overflowing', (tester) async {
    final container = await pumpHost(tester, onTap: (_) {});
    container.read(inAppNoticeProvider.notifier).state = notice(
      'long',
      body: List.filled(40, 'Very long notification message').join(' '),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('New promotion'), findsOneWidget);
  });

  testWidgets('renders in dark theme without overflow', (tester) async {
    final container = await pumpHost(
      tester,
      onTap: (_) {},
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
    );
    container.read(inAppNoticeProvider.notifier).state = notice('dark');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('New promotion'), findsOneWidget);
  });
}
