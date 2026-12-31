import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/empty_state/empty_state.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/page_skeletons/package_skeletons.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/network_recovery_controller.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/router/app_navigation.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../models/package_model/package_model.dart';
import '../../requests/installation_application/installation_form_launch.dart';
import '../components/luxury_package_card.dart';
import '../package_color.dart';
import 'package_catalog.dart';
import 'package_list_controller.dart';

/// Service picker, or the package list for a selected service.
class PackageListPage extends ConsumerWidget {
  const PackageListPage({super.key, this.catalog});

  final PackageCatalog? catalog;

  void _openDetail(BuildContext context, PackageCatalog catalog, String id) {
    context.pushNamedSafe(
      RouteNames.packageDetail,
      pathParameters: {'id': id},
      queryParameters: {'catalog': catalog.name},
    );
  }

  void _buy(
      BuildContext context, WidgetRef ref, PackageCatalog catalog, String id) {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = catalog;

    return AppCurvedScaffold(
      title: Text((selected?.labelKey ?? 'package.title').tr(context: context)),
      body: selected == null
          ? const _ServicePicker()
          : _CatalogPane(
              key: ValueKey('package-catalog-${selected.name}'),
              catalog: selected,
              onOpen: (id) => _openDetail(context, selected, id),
              onBuy: (id) => _buy(context, ref, selected, id),
            ),
    );
  }
}

class _ServicePicker extends StatelessWidget {
  const _ServicePicker();

  static const _services = [
    PackageCatalog.ftth,
    PackageCatalog.cgNet,
    PackageCatalog.cg,
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding:
          const EdgeInsets.fromLTRB(16, 24, 16, AppStyle.listPaddingBottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'package.choose_service'.tr(context: context),
                  style: AppTheme.english(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    height: AppTheme.lineHeightMyanmarSafe,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'package.choose_service_hint'.tr(context: context),
                style: AppTheme.bodySecondary(),
              ),
              const SizedBox(height: 20),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < _services.length; index++) ...[
                      if (index > 0) const SizedBox(width: 8),
                      Expanded(child: _ServiceCard(catalog: _services[index])),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.catalog});

  final PackageCatalog catalog;

  @override
  Widget build(BuildContext context) {
    final (icon, accent, description) = switch (catalog) {
      PackageCatalog.ftth => (
          Icons.cable_rounded,
          const Color(0xFF087767),
          'package.service_ftth_description',
        ),
      PackageCatalog.cgNet => (
          LucideIcons.wifi,
          AppColors.primary,
          'package.service_cg_net_description',
        ),
      PackageCatalog.cg => (
          LucideIcons.router,
          const Color(0xFF7135A7),
          'package.service_cg_router_description',
        ),
    };

    return Semantics(
      button: true,
      hint: description.tr(context: context),
      child: AppCard(
        key: ValueKey('package-service-${catalog.name}'),
        borderRadius: const BorderRadius.all(Radius.circular(3)),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 18),
        onTap: () => context.pushNamedSafe(
          RouteNames.packageCatalog,
          pathParameters: {'catalog': catalog.name},
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 26, color: accent),
            const SizedBox(height: 10),
            Text(
              catalog.labelKey.tr(context: context),
              textAlign: TextAlign.center,
              style: AppTheme.english(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.15,
                color: AppColors.textPrimary,
                height: AppTheme.lineHeightMyanmarSafe,
              ),
            ),
          ],
        ),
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
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Semantics(
                  header: true,
                  child: Text(
                    'package.available_plans'.tr(context: context),
                    style: AppTheme.sectionTitle(),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                16,
                12,
                16,
                AppStyle.listPaddingBottom,
              ),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) => SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:
                        ((constraints.crossAxisExtent + 12) ~/ 164).clamp(1, 4),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 232,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => hasPackages
                        ? _PackageCard(
                            model: snapshot.packages[index],
                            onOpen: onOpen,
                            onBuy: onBuy,
                          )
                        : const PackageCardSkeleton(),
                    childCount: hasPackages ? snapshot.packages.length : 4,
                  ),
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
    required this.onOpen,
    required this.onBuy,
  });

  final PackageModel model;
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
