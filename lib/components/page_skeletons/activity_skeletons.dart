import 'package:flutter/material.dart';

import '../../core/theme/app_style/app_style.dart';
import '../../core/widgets/shimmer/shimmer.dart';

/// Overview totals card on History.
class HistoryOverviewSkeleton extends StatelessWidget {
  const HistoryOverviewSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final card = ShimmerConfig.card(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AppShimmer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: card,
            borderRadius: AppStyle.borderRadiusListCard,
          ),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: 88, height: 24, borderRadius: 4),
                SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShimmerText(width: 64, height: 12),
                          SizedBox(height: 6),
                          ShimmerText(width: 96, height: 16),
                        ],
                      ),
                    ),
                    SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          ShimmerText(width: 64, height: 12),
                          SizedBox(height: 6),
                          ShimmerText(width: 96, height: 16),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                Divider(height: 1),
                SizedBox(height: 8),
                Row(
                  children: [
                    ShimmerText(width: 88, height: 11),
                    Spacer(),
                    ShimmerText(width: 72, height: 13),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// All / Top-Up / Package / Bill tabs.
class HistoryTabsSkeleton extends StatelessWidget {
  const HistoryTabsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: AppShimmer(
        child: Row(
          children: [
            ShimmerText(width: 36, height: 13),
            SizedBox(width: 18),
            ShimmerText(width: 52, height: 13),
            SizedBox(width: 18),
            ShimmerText(width: 64, height: 13),
            SizedBox(width: 18),
            ShimmerText(width: 32, height: 13),
          ],
        ),
      ),
    );
  }
}

/// History row: icon, title and amount, body, date and status.
class HistoryListSkeleton extends StatelessWidget {
  const HistoryListSkeleton({super.key, this.itemCount = 5});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 2),
        itemBuilder: (_, __) => const _ActivityRow(),
      ),
    );
  }
}

/// Service history uses the same row, always the bill icon and a debit amount.
class ServiceHistoryListSkeleton extends StatelessWidget {
  const ServiceHistoryListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const HistoryListSkeleton();
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow();

  @override
  Widget build(BuildContext context) {
    final card = ShimmerConfig.card(Theme.of(context).brightness);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: card,
        borderRadius: AppStyle.borderRadiusListCard,
      ),
      child: const Padding(
        padding: EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ShimmerBox(width: 38, height: 38, borderRadius: 8),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ShimmerText(width: 132, height: 14),
                        ),
                      ),
                      SizedBox(width: 10),
                      ShimmerText(width: 72, height: 13),
                    ],
                  ),
                  SizedBox(height: 5),
                  ShimmerText(width: 220, height: 14),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ShimmerText(width: 96, height: 12),
                        ),
                      ),
                      SizedBox(width: 10),
                      ShimmerBox(width: 72, height: 20, borderRadius: 4),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
