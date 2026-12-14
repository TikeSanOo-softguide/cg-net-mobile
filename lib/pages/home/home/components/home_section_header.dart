import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors/app_colors.dart';
import '../../../../core/theme/app_theme/app_theme.dart';

/// Shared home section title + See all. Same height / gap on every section.
class HomeSectionHeader extends StatelessWidget {
  const HomeSectionHeader({
    super.key,
    required this.title,
    this.onSeeAll,
    this.contentGap = titleToContent,
  });

  final String title;
  final VoidCallback? onSeeAll;
  final double contentGap;

  static const double sectionGap = 5;
  /// Gap under a title that sits inside its card (Services).
  static const double titleToContent = 12;
  /// Gap under a title that sits above its cards.
  static const double titleToCard = 5;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(
                  color: AppColors.textPrimary,
                  weight: FontWeight.w600,
                ).copyWith(
                  fontSize: 16,
                  height: AppTheme.lineHeightMyanmarSafe,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            if (onSeeAll != null)
              InkWell(
                onTap: onSeeAll,
                borderRadius: BorderRadius.circular(8),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'home.see_all'.tr(),
                    style: AppTheme.caption(
                      color: AppColors.primary,
                      weight: FontWeight.w500,
                    ).copyWith(
                      fontSize: 12,
                      height: AppTheme.lineHeightMyanmarSafe,
                    ),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: contentGap),
      ],
    );
  }
}
