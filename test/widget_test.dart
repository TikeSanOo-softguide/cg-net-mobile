import 'package:cg_net_mobile/components/activity_list_card/activity_list_card.dart';
import 'package:cg_net_mobile/components/app_card/app_card.dart';
import 'package:cg_net_mobile/core/theme/app_colors/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('activity row is taller and uses the app primary color',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActivityListCard(
            item: ActivityItem(
              id: 'h1',
              kind: ActivityKind.topUp,
              title: 'Top-up',
              subtitle: 'Points added to wallet',
              amount: 2500,
              createdAt: DateTime(2026, 1, 15),
              isCredit: true,
            ),
            index: 0,
          ),
        ),
      ),
    );

    expect(find.text('Top-up'), findsOneWidget);
    expect(find.text('+2,500 Pts'), findsOneWidget);

    final size = tester.getSize(find.byType(ActivityListCard));
    expect(size.height, greaterThanOrEqualTo(ActivityListCard.minHeight));

    final card = tester.widget<AppCard>(find.byType(AppCard));
    expect(card.color, AppColors.primarySoft);

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == AppColors.primary,
      ),
      findsOneWidget,
    );
  });
}
