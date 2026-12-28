import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_glass_tab_bar/app_glass_tab_bar.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/empty_state/empty_state.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/page_skeletons/glass_tab_bar_skeleton.dart';
import '../../../components/page_skeletons/package_skeletons.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/network_recovery_controller.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../models/package_model/package_model.dart';
import '../../requests/installation_application/installation_form_launch.dart';
import '../components/luxury_package_card.dart';
import '../package_color.dart';
import 'package_catalog.dart';
import 'package_list_controller.dart';
import '../../../core/router/app_navigation.dart';

/// Packages tab. CG-NET, FTTH, and CG Router share one card layout.
class PackageListPage extends ConsumerStatefulWidget {
  const PackageListPage({super.key});

  @override
  ConsumerState<PackageListPage> createState() => _PackageListPageState();
}

class _PackageListPageState extends ConsumerState<PackageListPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: PackageCatalog.values.length, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _openDetail(BuildContext context, PackageCatalog catalog, String id) {
    context.pushNamedSafe(
      RouteNames.packageDetail,
      pathParameters: {'id': id},
      queryParameters: {'catalog': catalog.name},
    );
  }

  void _buy(PackageCatalog catalog, String id) {
    final serviceType = catalog.installationServiceType;
    if (serviceType == null) {
      _openDetail(context, catalog, id);
      return;
    }
    openInstallationForProduct(
      context: context,
      ref: ref,
      serviceType: serviceType,
      productId: id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.languageCode;
    final packageState = ref.watch(packageListControllerProvider);
    final showTabs = packageState.catalogs.values.any(
      (snapshot) =>
          snapshot.status == PackageListStatus.data ||
          snapshot.status == PackageListStatus.empty,
    );
    final showTabSkeleton = !showTabs && packageState.isAnyLoading;

    return AppCurvedScaffold(
      key: ValueKey('package-list-$locale'),
      title: Text('package.title'.tr()),
      showBack: false,
      body: Column(
        children: [
          if (showTabs)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: AppGlassTabBar(
                controller: _tabs,
                labels: [
                  for (final catalog in PackageCatalog.values) catalog.labelKey,
                ],
              ),
            )
          else if (showTabSkeleton)
            GlassTabBarSkeleton(tabCount: PackageCatalog.values.length),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                for (final catalog in PackageCatalog.values)
                  _CatalogPane(
                    key: ValueKey('package-catalog-$locale-${catalog.name}'),
                    catalog: catalog,
                    onOpen: (id) => _openDetail(context, catalog, id),
                    onBuy: (id) => _buy(catalog, id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogPane extends ConsumerWidget {
  const _CatalogPane({
    super.key,
    required this.catalog,
    required this.onOpen,
    required this.onBuy,
  });

  final PackageCatalog catalog;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onBuy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(packageListControllerProvider).of(catalog);
    final hasPackages = snapshot.packages.isNotEmpty;
    final unreachable = isUnreachableMessage(snapshot.errorMessage);
    final serverDown = isServerUnavailableMessage(snapshot.errorMessage);

    if (hasPackages || snapshot.status == PackageListStatus.loading) {
      return _refreshable(
        ref,
        CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                16,
                12,
                16,
                AppStyle.listPaddingBottom,
              ),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 232,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => hasPackages
                      ? _PackageCard(
                          model: snapshot.packages[index],
                          index: index,
                          onOpen: onOpen,
                          onBuy: onBuy,
                        )
                      : const PackageCardSkeleton(),
                  childCount: hasPackages ? snapshot.packages.length : 4,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (snapshot.status == PackageListStatus.error) {
      return _refreshable(
        ref,
        _scrollableFill(
          unreachable
              ? OfflineEmptyState(
                  scrollable: false,
                  onRetry: () => _retry(ref, snapshot),
                )
              : serverDown
                  ? ServerUnavailableEmptyState(
                      scrollable: false,
                      recoveryKey: 'package-list-${catalog.name}',
                      onRetry: () => _retry(ref, snapshot),
                    )
                  : EmptyState(
                      iconAsset: QuickActionIconChip.failAsset,
                      iconBackground: QuickActionIconChip.failSoft,
                      iconTint: QuickActionIconChip.failAccent,
                      title: 'common.error'.tr(),
                      message: apiMessageText(snapshot.errorMessage),
                      actionLabel: 'common.retry'.tr(),
                      onAction: () => _retry(ref, snapshot),
                    ),
        ),
      );
    }

    return _refreshable(
      ref,
      _scrollableFill(
        EmptyState(
          iconAsset: QuickActionIconChip.packageAsset,
          iconBackground: QuickActionIconChip.packageSoft,
          title: 'package.empty_title'.tr(),
          message: 'package.empty_body'.tr(),
          actionLabel: 'common.retry'.tr(),
          onAction: () =>
              ref.read(packageListControllerProvider.notifier).load(),
        ),
      ),
    );
  }

  Widget _refreshable(WidgetRef ref, Widget child) {
    return AppRefreshIndicator(
      color: AppColors.primary,
      recoveryKey: 'package-list-${catalog.name}',
      onRefresh: () => ref.read(packageListControllerProvider.notifier).load(
            silent: true,
          ),
      child: child,
    );
  }

  Widget _scrollableFill(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: constraints.maxHeight, child: child),
          ],
        );
      },
    );
  }

  void _retry(WidgetRef ref, PackageCatalogSnapshot snapshot) {
    final notifier = ref.read(packageListControllerProvider.notifier);
    if (isUnreachableMessage(snapshot.errorMessage)) {
      armOfflineRetry(
        recovery: ref.read(networkRecoveryControllerProvider),
        key: 'package-list-load-${catalog.name}',
        reload: () => notifier.load(rethrowOffline: true),
      );
      return;
    }
    notifier.load();
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({
    required this.model,
    required this.index,
    required this.onOpen,
    required this.onBuy,
  });

  final PackageModel model;
  final int index;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onBuy;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.languageCode;
    final line = model.lineFor(locale).trim();
    final name = model.nameFor(locale).trim();
    final cycle = [
      if (model.termMonths != null) '${model.termMonths}',
      model.billingCycle.trim(),
    ].join();

    return LuxuryPackageCard(
      title: line.isNotEmpty ? line : name,
      productId: model.id,
      lineLabel: line,
      priceLabel: '${model.price}',
      periodLabel: cycle,
      dataLabel: model.dataLimit.trim(),
      speedLabel: model.speed.trim(),
      popular: model.recommended,
      accent: PackageColor.resolve(hex: model.displayColor),
      compact: true,
      onTap: () => onOpen(model.id),
      onBuy: () => onBuy(model.id),
    );
  }
}
