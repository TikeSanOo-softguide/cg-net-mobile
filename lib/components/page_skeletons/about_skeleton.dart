import 'package:flutter/material.dart';

import '../../core/theme/app_style/app_style.dart';
import '../../core/widgets/shimmer/shimmer.dart';

/// About: overview card (logo, version, details) and release notes card.
class AboutVersionSkeleton extends StatelessWidget {
  const AboutVersionSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final card = ShimmerConfig.card(Theme.of(context).brightness);
    return AppShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: card,
              borderRadius: AppStyle.borderRadiusListCard,
            ),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      ShimmerText(width: 42, height: 42, borderRadius: 10),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerText(width: 104, height: 14),
                            SizedBox(height: 6),
                            ShimmerText(width: 76, height: 10),
                          ],
                        ),
                      ),
                      ShimmerText(width: 64, height: 20, borderRadius: 6),
                    ],
                  ),
                  SizedBox(height: 14),
                  ShimmerText(width: 168, height: 22, borderRadius: 999),
                  SizedBox(height: 16),
                  _Info(),
                  SizedBox(height: 16),
                  _Info(),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: card,
              borderRadius: AppStyle.borderRadiusListCard,
            ),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerText(width: 112, height: 14),
                  SizedBox(height: 12),
                  ShimmerText(width: 240, height: 12),
                  SizedBox(height: 10),
                  ShimmerText(width: 200, height: 12),
                  SizedBox(height: 10),
                  ShimmerText(width: 168, height: 12),
                  SizedBox(height: 16),
                  _Info(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        ShimmerText(width: 17, height: 17, borderRadius: 6),
        SizedBox(width: 10),
        ShimmerText(width: 96, height: 12),
        Spacer(),
        ShimmerText(width: 64, height: 12),
      ],
    );
  }
}
