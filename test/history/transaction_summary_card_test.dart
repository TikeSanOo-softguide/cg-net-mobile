import 'package:cg_net_mobile/core/theme/app_colors/app_colors.dart';
import 'package:cg_net_mobile/pages/home/history/components/transaction_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('history summary is taller and uses the app primary color',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: TransactionSummaryCard(
                title: 'Transaction summary',
                receivedLabel: 'Received',
                spentLabel: 'Spent',
                countLabel: '2 txs',
                receivedAmount: 2600,
                spentAmount: 500,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(TransactionSummaryCard.surfaceKey), findsOneWidget);
    expect(find.text('Transaction summary'), findsOneWidget);
    expect(find.text('+2,600 Pts'), findsOneWidget);
    expect(find.text('-500 Pts'), findsOneWidget);

    final size = tester.getSize(find.byKey(TransactionSummaryCard.surfaceKey));
    expect(size.height, greaterThanOrEqualTo(TransactionSummaryCard.minHeight));

    final decorated = tester.widget<DecoratedBox>(
      find.byKey(TransactionSummaryCard.surfaceKey),
    );
    final decoration = decorated.decoration as BoxDecoration;
    expect(decoration.color, AppColors.primary);
  });
}
