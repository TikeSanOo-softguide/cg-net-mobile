import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_style/app_style.dart';
import '../../core/theme/app_theme/app_theme.dart';

/// Segmented tabs — taller track, liquid primary-light sliding pill.
class AppGlassTabBar extends StatelessWidget {
  const AppGlassTabBar({
    super.key,
    required this.controller,
    required this.labels,
    this.compact = false,
  });

  final TabController controller;
  final List<String> labels;
  final bool compact;

  double get _height => compact ? 36 : 50;
  double get _pad => compact ? 3 : 4;
  double get _pillInsetV => compact ? 2 : 3;
  double get _fontSize => compact ? 12 : 15;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.languageCode;

    return Container(
      key: ValueKey('glass-tabs-$locale'),
      height: _height,
      padding: EdgeInsets.all(_pad),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppStyle.borderRadiusListCard,
        border: Border.all(color: AppColors.borderLight, width: 0.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / labels.length;
          final pillHeight = constraints.maxHeight;

          return AnimatedBuilder(
            animation: controller.animation ?? controller,
            builder: (context, _) {
              final value =
                  controller.animation?.value ?? controller.index.toDouble();

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Horizontally sliding selected pill (follows swipe + tap).
                  Positioned(
                    left: value * tabWidth,
                    top: _pillInsetV,
                    width: tabWidth,
                    height: pillHeight - _pillInsetV * 2,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(compact ? 6 : 8),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < labels.length; i++)
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                if (controller.index == i) return;
                                controller.animateTo(
                                  i,
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeOutCubic,
                                );
                              },
                              borderRadius: BorderRadius.circular(compact ? 6 : 8),
                              splashColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              child: SizedBox(
                                height: pillHeight,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Text(
                                        labels[i].tr(),
                                        maxLines: 1,
                                        softWrap: false,
                                        style: AppTheme.english(
                                          fontSize: _fontSize,
                                          fontWeight: FontWeight.w500,
                                          color: Color.lerp(
                                            AppColors.textMuted,
                                            AppColors.primary,
                                            _selectionStrength(value, i),
                                          ),
                                          height: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// 1 when pill is fully on [index], 0 when far away — smooth color blend.
  static double _selectionStrength(double value, int index) {
    final distance = (value - index).abs();
    if (distance >= 1) return 0;
    return 1 - distance;
  }
}
