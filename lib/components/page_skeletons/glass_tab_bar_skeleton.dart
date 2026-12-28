import 'package:flutter/material.dart';

import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_style/app_style.dart';
import '../../core/widgets/shimmer/shimmer.dart';

/// Placeholder for [AppGlassTabBar] until the list has data.
///
/// Matches the real segmented control: rounded surface track with a hairline
/// border, the selected pill on the first tab, and one shimmer label per tab.
class GlassTabBarSkeleton extends StatelessWidget {
  const GlassTabBarSkeleton({
    super.key,
    this.compact = false,
    this.tabCount = 4,
  }) : assert(tabCount > 0);

  final bool compact;
  final int tabCount;

  static const _labelWidthFactors = [0.42, 0.58, 0.46, 0.54];

  @override
  Widget build(BuildContext context) {
    final height = compact ? 36.0 : 50.0;
    final pad = compact ? 3.0 : 4.0;
    final pillInsetV = compact ? 2.0 : 3.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: AppShimmer(
        child: Container(
          height: height,
          padding: EdgeInsets.all(pad),
          decoration: BoxDecoration(
            color: ShimmerConfig.card(Theme.of(context).brightness),
            borderRadius: AppStyle.borderRadiusListCard,
            border: Border.all(color: AppColors.borderLight, width: 0.5),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth = constraints.maxWidth / tabCount;

              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: pillInsetV,
                    width: tabWidth,
                    height: constraints.maxHeight - pillInsetV * 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(compact ? 6 : 8),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < tabCount; i++)
                        Expanded(
                          child: Center(
                            child: FractionallySizedBox(
                              widthFactor: _labelWidthFactors[
                                  i % _labelWidthFactors.length],
                              child: ShimmerText(
                                width: double.infinity,
                                height: compact ? 9 : 12,
                                borderRadius: 6,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
