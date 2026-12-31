import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../components/app_card/app_card.dart';
import '../../../../components/app_dialog/app_dialog.dart';
import '../../../../core/router/route_names/route_names.dart';
import '../../../../core/theme/app_colors/app_colors.dart';
import '../../../../core/theme/app_style/app_style.dart';
import '../../../../core/theme/app_theme/app_theme.dart';
import 'home_header.dart';
import 'home_section_header.dart';
import '../../../../core/router/app_navigation.dart';

/// Home service icons — one main [AppCard] with flat tinted PNG tiles.
class HomeServicesSection extends ConsumerWidget {
  const HomeServicesSection({super.key});

  List<_ServiceItem> get _homeItems => [
        _ServiceItem(
          id: 'pay_bill',
          asset: 'assets/images/services/pay_bill.png',
          label: 'home.service_pay'.tr(),
          color: const Color(0xFF0100CA),
        ),
        _ServiceItem(
          id: 'history',
          asset: 'assets/images/services/check_bill.png',
          label: 'home.service_history'.tr(),
          color: const Color(0xFF0D9488),
        ),
        _ServiceItem(
          id: 'package',
          icon: Icons.widgets,
          label: 'home.service_package'.tr(),
          color: const Color(0xFF7A0BC0),
        ),
        _ServiceItem(
          id: 'installation',
          asset: 'assets/images/services/installation.png',
          label: 'home.service_packages'.tr(),
          color: const Color(0xFFDA0C81),
        ),
        _ServiceItem(
          id: 'complaint',
          asset: 'assets/images/services/complaint.png',
          label: 'home.service_support'.tr(),
          color: const Color(0xFFFF0000),
        ),
        _ServiceItem(
          id: 'relocation',
          asset: 'assets/images/services/relocation.png',
          label: 'home.service_alerts'.tr(),
          color: const Color(0xFF1B4EF5),
        ),
      ];

  List<_ServiceItem> get _extraItems => [
        _ServiceItem(
          id: 'change_plan',
          asset: 'assets/images/services/change_plan.png',
          label: 'home.service_change_plan'.tr(),
          color: const Color(0xFF7A0BC0),
        ),
        _ServiceItem(
          id: 'change_wifi',
          asset: 'assets/images/services/change_wifi.png',
          label: 'home.service_change_wifi'.tr(),
          color: const Color(0xFFF25912),
        ),
      ];

  Future<void> _onServiceTap(
    BuildContext context,
    WidgetRef ref,
    _ServiceItem item, {
    bool fromSheet = false,
  }) async {
    if (item.id == 'package') {
      final router = GoRouter.of(context);
      if (fromSheet) {
        Navigator.of(context).pop();
      }
      router.pushNamedSafe(RouteNames.packageList);
      return;
    }
    if (item.id == 'pay_bill') {
      final isBound = await ensureBoundBroadband(context, ref);
      if (!context.mounted || isBound == null) return;
    } else if (item.id != 'installation' && item.id != 'show_room') {
      final isBound = await ensureBoundBroadband(context, ref);
      if (!context.mounted || isBound == null) return;
      if (!isBound) {
        await showAppAlertModal(
          context,
          message: 'home.service_bind_required'.tr(),
        );
        return;
      }
    }

    final router = GoRouter.of(context);
    if (fromSheet) {
      Navigator.of(context).pop();
    }
    router.pushNamedSafe(
      RouteNames.servicePlaceholder,
      pathParameters: {'id': item.id},
    );
  }

  Future<void> _openServicesDrawer(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final homeItems = _homeItems;
    final extraItems = _extraItems;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 340),
        reverseDuration: Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppStyle.radiusCurve),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppStyle.spaceLg,
              12,
              AppStyle.spaceLg,
              AppStyle.spaceMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppStyle.spaceMd),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'home.services'.tr(),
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
                    Material(
                      color: AppColors.primarySoft,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        splashColor: Colors.transparent,
                        highlightColor: Colors.transparent,
                        onTap: () => Navigator.of(sheetContext).pop(),
                        child: const SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            LucideIcons.x,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppStyle.spaceLg),
                _ServiceGrid(
                  items: homeItems.take(3).toList(),
                  onTap: (item) => _onServiceTap(
                    sheetContext,
                    ref,
                    item,
                    fromSheet: true,
                  ),
                ),
                const SizedBox(height: 8),
                _ServiceGrid(
                  items: homeItems.skip(3).take(3).toList(),
                  onTap: (item) => _onServiceTap(
                    sheetContext,
                    ref,
                    item,
                    fromSheet: true,
                  ),
                ),
                const SizedBox(height: 8),
                _ServiceGrid(
                  items: extraItems,
                  onTap: (item) => _onServiceTap(
                    sheetContext,
                    ref,
                    item,
                    fromSheet: true,
                  ),
                ),
                ],
              ),
            ),
          );
        },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final _ = context.locale;
    final items = _homeItems;

    return Padding(
      padding: AppStyle.pagePaddingH,
      child: AppCard(
        elevated: false,
        bordered: false,
        borderRadius: AppStyle.borderRadiusSm,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSectionHeader(
              title: 'home.services'.tr(),
              onSeeAll: () => _openServicesDrawer(context, ref),
            ),
            _ServiceGrid(
              items: items.take(3).toList(),
              onTap: (item) => _onServiceTap(context, ref, item),
            ),
            const SizedBox(height: 12),
            _ServiceGrid(
              items: items.skip(3).take(3).toList(),
              onTap: (item) => _onServiceTap(context, ref, item),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceGrid extends StatelessWidget {
  const _ServiceGrid({
    required this.items,
    required this.onTap,
  });

  final List<_ServiceItem> items;
  final ValueChanged<_ServiceItem> onTap;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: _ServiceTile(
              item: items[i],
              onTap: () => onTap(items[i]),
            ),
          ),
        ],
        for (var i = items.length; i < 3; i++) ...[
          const SizedBox(width: _gap),
          const Expanded(child: SizedBox()),
        ],
      ],
    );
  }
}

class _ServiceItem {
  const _ServiceItem({
    required this.id,
    required this.label,
    required this.color,
    this.asset,
    this.icon,
  }) : assert(asset != null || icon != null);

  final String id;
  final String? asset;
  final IconData? icon;
  final String label;
  final Color color;
}

/// Flat service tile inside the main [AppCard] (no per-item card).
class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.item,
    required this.onTap,
  });

  final _ServiceItem item;
  final VoidCallback onTap;

  static const double _iconSize = 36;

  @override
  Widget build(BuildContext context) {
    final color = item.color;
    final drawnSize = _iconSize;
    // PNGs are pure black silhouettes; srcIn applies the exact hex brightly.
    final iconWidget = item.asset != null
        ? ColorFiltered(
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            child: Image.asset(
              item.asset!,
              width: drawnSize,
              height: drawnSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              isAntiAlias: true,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Icon(
                item.icon ?? Icons.image_not_supported_outlined,
                size: drawnSize,
                color: color,
              ),
            ),
          )
        : Icon(
            item.icon,
            size: drawnSize,
            color: color,
          );

    return InkWell(
      onTap: onTap,
      borderRadius: AppStyle.borderRadiusSm,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        // Extra vertical room → taller services card, clearer vibe.
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget,
            const SizedBox(height: 10),
            Text(
              item.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
