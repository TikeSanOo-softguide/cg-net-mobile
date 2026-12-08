import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/activity_filter_drawer/activity_filter_drawer.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/empty_state/empty_state.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../components/page_skeletons/activity_skeletons.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/network/network_recovery_controller.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/date_time_format.dart';
import '../../../data/history/history_repository.dart';
import '../../../models/history_model/history_model.dart';
import '../../package/package_detail/package_buy_result.dart';
import '../pay_bill/pay_bill_result.dart';
import '../top_up/top_up_result.dart';
import 'wallet_ledger_result.dart';

final quickActionHistoryProvider =
    FutureProvider.autoDispose.family<List<HistoryModel>, String?>(
  (ref, type) => ref.watch(historyRepositoryProvider).fetch(type: type),
);

final historyFlowTotalsProvider = FutureProvider.autoDispose
    .family<({num incoming, num outgoing}), String>(
  (ref, range) {
    final parts = range.split('|');
    return ref.watch(historyRepositoryProvider).fetchFlowTotals(
          from: DateTime.parse(parts.first),
          to: DateTime.parse(parts.last),
        );
  },
);

/// Stays true after any history tab receives a list, including an empty one.
final historyTabsReadyProvider = StateProvider.autoDispose<bool>((ref) => false);

String _historyRangeKey(ActivityDateFilter filter) {
  String day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
  return '${day(filter.start)}|${day(filter.end)}';
}

/// History — tabs: All / Top-Up / Package / Bill.
class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late ActivityDateFilter _filter;

  static const _tabLabels = [
    'history.tab_all',
    'history.tab_topup',
    'history.tab_package',
    'history.tab_bill',
  ];
  static const _tabTypes = [
    null,
    'topup',
    'wifi_package',
    'ftth_bill',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _filter = ActivityDateFilter.defaults();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _openFilter() async {
    final result = await showActivityFilterDrawer(
      context,
      initial: _filter,
    );
    if (result != null && mounted) {
      setState(() => _filter = result);
    }
  }

  Future<void> _reloadHistory() async {
    final rangeKey = _historyRangeKey(_filter);
    ref.invalidate(historyFlowTotalsProvider(rangeKey));
    for (final type in _tabTypes) {
      ref.invalidate(quickActionHistoryProvider(type));
    }
    try {
      await Future.wait([
        ref.read(historyFlowTotalsProvider(rangeKey).future),
        ..._tabTypes.map(
          (type) => ref.read(quickActionHistoryProvider(type).future),
        ),
      ]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(appLocaleProvider);
    final tabsReady = ref.watch(historyTabsReadyProvider);
    final opening = ref.watch(quickActionHistoryProvider(null));
    final showTabs = tabsReady || opening.hasValue;
    final showTabSkeleton = !showTabs && opening.isLoading;
    final rangeKey = _historyRangeKey(_filter);
    final totals = ref.watch(historyFlowTotalsProvider(rangeKey));
    final showOverviewSkeleton = totals.isLoading && !totals.hasValue;

    return AppCurvedScaffold(
      key: ValueKey('history-$locale'),
      title: Text('history.title'.tr()),
      showBack: true,
      onBack: () => context.pop(),
      trailingIcon: LucideIcons.sliders_horizontal,
      onTrailingPressed: _openFilter,
      body: AppRefreshIndicator(
        nested: true,
        color: AppColors.primary,
        recoveryKey: 'history-page',
        onRefresh: _reloadHistory,
        child: NestedScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: showOverviewSkeleton
                  ? const HistoryOverviewSkeleton()
                  : _HistoryFlowCard(
                      filter: _filter,
                      incoming: totals.valueOrNull?.incoming,
                      outgoing: totals.valueOrNull?.outgoing,
                      loading: false,
                    ),
            ),
            SliverToBoxAdapter(
              child: showTabs
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: _HistoryPlainTabs(
                        controller: _tabController,
                        labels: _tabLabels,
                      ),
                    )
                  : showTabSkeleton
                      ? const HistoryTabsSkeleton()
                      : const SizedBox.shrink(),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            physics: showTabs
                ? null
                : const NeverScrollableScrollPhysics(),
            children: [
              for (var t = 0; t < 4; t++)
                _HistoryList(
                  key: ValueKey(
                    'history-list-$locale-$t-${_filter.period}-${_filter.start}-${_filter.end}',
                  ),
                  type: _tabTypes[t],
                  filter: _filter,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryFlowCard extends StatelessWidget {
  const _HistoryFlowCard({
    required this.filter,
    required this.incoming,
    required this.outgoing,
    required this.loading,
  });

  final ActivityDateFilter filter;
  final num? incoming;
  final num? outgoing;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale;
    final monthLabel = DateFormat.yMMMM(locale.toString()).format(filter.start);
    final pts = 'topup.pts'.tr();

    String money(num value, {required bool credit}) {
      final amount = NumberFormat('#,##0.0', 'en').format(value.abs());
      return '${credit ? '+' : '-'}$amount $pts';
    }

    final incomingValue = incoming ?? 0;
    final outgoingValue = outgoing ?? 0;
    const spentColor = Color(0xFFD90000);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AppCard(
        elevated: false,
        bordered: false,
        padding: EdgeInsets.zero,
        borderRadius: AppStyle.borderRadiusListCard,
        color: AppColors.surface,
        child: Stack(
          children: [
            const Positioned.fill(child: _HistoryDotField()),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 24, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: AppStyle.borderRadiusStatusChip,
                    ),
                    child: Text(
                      monthLabel,
                      style: AppTheme.english(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _HistoryFlowSide(
                          icon: LucideIcons.arrow_down_left,
                          label: 'history.summary_in'.tr(),
                          value: loading
                              ? '—'
                              : money(incomingValue, credit: true),
                          color: QuickActionIconChip.successAccent,
                          alignEnd: false,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 42,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: AppColors.borderLight,
                      ),
                      Expanded(
                        child: _HistoryFlowSide(
                          icon: LucideIcons.arrow_up_right,
                          label: 'history.summary_out'.tr(),
                          value: loading
                              ? '—'
                              : money(outgoingValue, credit: false),
                          color: spentColor,
                          alignEnd: true,
                        ),
                      ),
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

class _HistoryDotField extends StatelessWidget {
  const _HistoryDotField();

  /// x, y in -1..1 (Align), size, fade toward primaryLight.
  static const _dots = <(double x, double y, double size, double fade)>[
    (-0.9, -0.78, 6, 0.15),
    (-0.72, -0.86, 4, 0.45),
    (-0.86, -0.48, 4, 0.5),
    (0.9, -0.78, 6, 0.15),
    (0.72, -0.86, 4, 0.45),
    (0.86, -0.48, 4, 0.5),
    (-0.9, 0.78, 6, 0.15),
    (-0.72, 0.86, 4, 0.45),
    (-0.86, 0.48, 4, 0.5),
    (0.9, 0.78, 6, 0.15),
    (0.72, 0.86, 4, 0.45),
    (0.86, 0.48, 4, 0.5),
    (-0.22, 0.62, 4, 0.58),
    (0.26, -0.58, 3, 0.65),
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          for (final dot in _dots)
            Align(
              alignment: Alignment(dot.$1, dot.$2),
              child: _HistoryDot(
                size: dot.$3,
                opacity: 0.9,
                color: Color.lerp(
                  AppColors.primaryMuted,
                  AppColors.primaryLight,
                  dot.$4,
                )!,
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryDot extends StatelessWidget {
  const _HistoryDot({
    required this.size,
    this.opacity = 1,
    this.filled = true,
    this.color = AppColors.primary,
  });

  final double size;
  final double opacity;
  final bool filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: filled,
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _HistoryFlowSide extends StatelessWidget {
  const _HistoryFlowSide({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.alignEnd,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final cross = alignEnd
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;

    return Column(
      crossAxisAlignment: cross,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!alignEnd) ...[
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: AppTheme.english(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
            if (alignEnd) ...[
              const SizedBox(width: 6),
              Icon(icon, size: 16, color: color),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.english(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _HistoryPlainTabs extends StatelessWidget {
  const _HistoryPlainTabs({
    required this.controller,
    required this.labels,
  });

  final TabController controller;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller.animation ?? controller,
      builder: (context, _) {
        final value = controller.animation?.value ?? controller.index.toDouble();
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Padding(
                  padding:
                      EdgeInsets.only(right: i == labels.length - 1 ? 0 : 18),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (controller.index == i) return;
                      controller.animateTo(
                        i,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            labels[i].tr(),
                            style: AppTheme.english(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color.lerp(
                                AppColors.textMuted,
                                AppColors.primary,
                                _tabStrength(value, i),
                              ),
                              height: 1.2,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 2,
                            decoration: BoxDecoration(
                              color: Color.lerp(
                                Colors.transparent,
                                AppColors.primary,
                                _tabStrength(value, i),
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static double _tabStrength(double value, int index) {
    final distance = (value - index).abs();
    if (distance >= 1) return 0;
    return 1 - distance;
  }
}

class _HistoryList extends ConsumerWidget {
  const _HistoryList({
    super.key,
    required this.type,
    required this.filter,
  });

  final String? type;
  final ActivityDateFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(quickActionHistoryProvider(type));

    final cached = history.valueOrNull;
    if (cached != null && !ref.read(historyTabsReadyProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(historyTabsReadyProvider.notifier).state = true;
      });
    }

    return cached != null
        ? _historyItems(context, ref, cached)
        : history.isLoading
            ? const HistoryListSkeleton()
            : _pullableFill(
                isUnreachableError(history.error)
                    ? OfflineEmptyState(
                        scrollable: false,
                        onRetry: () {
                          armOfflineRetry(
                            recovery: ref
                                .read(networkRecoveryControllerProvider),
                            key: 'history-${type ?? 'all'}-reload',
                            reload: () async {
                              ref.invalidate(
                                quickActionHistoryProvider(type),
                              );
                              try {
                                await Future.wait([
                                  ref.read(
                                    historyFlowTotalsProvider(
                                      _historyRangeKey(filter),
                                    ).future,
                                  ),
                                  ref.read(
                                    quickActionHistoryProvider(type).future,
                                  ),
                                ]);
                              } catch (error) {
                                if (isOfflineError(error)) {
                                  throw const ApiException(
                                    ApiFailure.offline,
                                  );
                                }
                              }
                            },
                          );
                        },
                      )
                    : isServerUnavailableError(history.error)
                        ? ServerUnavailableEmptyState(
                            scrollable: false,
                            recoveryKey: 'history-${type ?? 'all'}',
                            onRetry: () {
                              ref.invalidate(
                                historyFlowTotalsProvider(
                                  _historyRangeKey(filter),
                                ),
                              );
                              ref.invalidate(quickActionHistoryProvider(type));
                            },
                          )
                        : EmptyState(
                            iconAsset: QuickActionIconChip.historyAsset,
                            iconBackground: QuickActionIconChip.historySoft,
                            title: 'common.error'.tr(),
                            message: apiErrorText(
                              history.error ?? 'common.error',
                            ),
                            actionLabel: 'common.retry'.tr(),
                            onAction: () {
                              ref.invalidate(quickActionHistoryProvider(type));
                            },
                          ),
              );
  }

  Widget _historyItems(
    BuildContext context,
    WidgetRef ref,
    List<HistoryModel> items,
  ) {
    final filteredItems = items
        .where((item) => filter.matches(item.createdAt.toLocal()))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (filteredItems.isEmpty) return _pullableFill(_emptyState());

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: filteredItems.length,
      separatorBuilder: (_, __) => const SizedBox(height: 2),
      itemBuilder: (context, index) {
        final item = filteredItems[index];
        return _HistoryRow(
          item: item,
          onTap: _canOpen(item) ? () => _openDetail(context, ref, item) : null,
        );
      },
    );
  }

  Widget _pullableFill(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(height: constraints.maxHeight, child: child),
        );
      },
    );
  }

  Widget _emptyState() {
    final (asset, background) = switch (type) {
      'topup' => (
          QuickActionIconChip.topUpHistoryAsset,
          QuickActionIconChip.topUpSoft,
        ),
      'wifi_package' => (
          'assets/images/services/subscription.png',
          AppColors.primaryLight,
        ),
      'ftth_bill' => (
          QuickActionIconChip.billAsset,
          QuickActionIconChip.billSoft,
        ),
      _ => (
          QuickActionIconChip.historyAsset,
          QuickActionIconChip.historySoft,
        ),
    };
    return EmptyState(
      iconAsset: asset,
      iconTint: type == 'wifi_package'
          ? AppColors.primary
          : type == 'topup'
              ? AppColors.primary
              : null,
      iconBackground: background,
      title: 'history.empty_title'.tr(),
      message: 'history.empty_body'.tr(),
    );
  }
}

bool _canOpen(HistoryModel item) {
  final type = item.type.toLowerCase();
  final status = item.status.toLowerCase();
  final pending = PayBillResult.isPendingStatus(status);
  return switch (type) {
    'topup' => status == 'completed' || status == 'failed' || pending,
    'wifi_package' =>
      status == 'completed' || status == 'failed' || pending,
    'ftth_bill' || 'cg_bill' => status == 'completed' || pending,
    'refund' || 'adjustment' || 'adjust' => true,
    _ => false,
  };
}

String _packageDuration(String cycle, String unit) {
  return [cycle.trim(), unit.trim()].where((part) => part.isNotEmpty).join();
}

Future<void> _openDetail(
  BuildContext context,
  WidgetRef ref,
  HistoryModel item,
) async {
  final HistoryModel detail;
  try {
    detail = await ref.read(historyRepositoryProvider).fetchById(item.id);
  } catch (_) {
    return;
  }
  if (!context.mounted) return;

  final type = detail.type.toLowerCase();
  final status = detail.status.toLowerCase();
  final pending = PayBillResult.isPendingStatus(status);
  final amount = detail.amount?.round() ?? 0;
  final transactionId = detail.transactionNo ?? '';

  if (type == 'topup') {
    final serial = detail.serialMasked;
    final result = status == 'failed'
        ? TopUpResult.failure(
            amountPoints: amount,
            serialRaw: serial,
            transactionId: transactionId,
            orderNo: detail.orderNo,
            occurredAt: detail.createdAt,
          )
        : pending
            ? TopUpResult.pending(
                amountPoints: amount,
                serialRaw: serial,
                transactionId: transactionId,
                orderNo: detail.orderNo,
                occurredAt: detail.createdAt,
              )
            : TopUpResult.success(
                amountPoints: amount,
                serialRaw: serial,
                transactionId: transactionId,
                orderNo: detail.orderNo,
                occurredAt: detail.createdAt,
              );
    final route = status == 'failed'
        ? RouteNames.topUpFailure
        : pending
            ? RouteNames.topUpPending
            : RouteNames.topUpSuccess;
    await context.pushNamed(
      route,
      extra: result,
      queryParameters:
          status == 'completed' ? const {'hideDone': '1'} : const {},
    );
    return;
  }

  if (type == 'wifi_package') {
    final title = detail.productName.trim().isEmpty
        ? 'history.tab_package'.tr()
        : detail.productName.trim();
    final duration =
        _packageDuration(detail.monthCycle, detail.monthCycleUnit);
    final review = PackageBuyResult.isReviewStatus(status);
    final processing = PackageBuyResult.isProcessingStatus(status);
    final result = status == 'failed'
        ? PackageBuyResult.failure(
            packageId: detail.productId,
            packageTitle: title,
            pricePoints: amount,
            autoRenew: false,
            transactionId: transactionId,
            orderNo: detail.orderNo,
            speedMbps: detail.productSpeed,
            duration: duration,
            occurredAt: detail.createdAt,
            errorTitleKey:
                MessageCodes.locKey(MessageCodes.pkgActivationRefunded),
            errorBodyKey:
                MessageCodes.locKeyBody(MessageCodes.pkgActivationRefunded),
          )
        : review
            ? PackageBuyResult.review(
                packageId: detail.productId,
                packageTitle: title,
                pricePoints: amount,
                autoRenew: false,
                transactionId: transactionId,
                orderNo: detail.orderNo,
                speedMbps: detail.productSpeed,
                duration: duration,
                occurredAt: detail.createdAt,
              )
            : processing
                ? PackageBuyResult.processing(
                    packageId: detail.productId,
                    packageTitle: title,
                    pricePoints: amount,
                    autoRenew: false,
                    transactionId: transactionId,
                    orderNo: detail.orderNo,
                    speedMbps: detail.productSpeed,
                    duration: duration,
                    occurredAt: detail.createdAt,
                  )
                : PackageBuyResult.success(
                    packageId: detail.productId,
                    packageTitle: title,
                    pricePoints: amount,
                    autoRenew: false,
                    transactionId: transactionId,
                    orderNo: detail.orderNo,
                    speedMbps: detail.productSpeed,
                    duration: duration,
                    occurredAt: detail.createdAt,
                  );
    final route = status == 'failed'
        ? RouteNames.packageBuyFailure
        : review
            ? RouteNames.packageBuyReview
            : processing
                ? RouteNames.packageBuyProcessing
                : RouteNames.packageBuySuccess;
    await context.pushNamed(
      route,
      extra: result,
      queryParameters:
          status == 'completed' ? const {'hideDone': '1'} : const {},
    );
    return;
  }

  if (type == 'ftth_bill' || type == 'cg_bill') {
    final review = PayBillResult.isReviewStatus(status);
    final processing = PayBillResult.isProcessingStatus(status);
    final result = review
        ? PayBillResult.review(
            amountPoints: amount,
            account: detail.account,
            serviceType: detail.serviceType,
            productLabel: detail.productName,
            speed: detail.productSpeed,
            transactionId: transactionId,
            orderNo: detail.orderNo,
            occurredAt: detail.createdAt,
            remark: detail.remark,
          )
        : processing
            ? PayBillResult.pending(
                amountPoints: amount,
                account: detail.account,
                serviceType: detail.serviceType,
                productLabel: detail.productName,
                speed: detail.productSpeed,
                transactionId: transactionId,
                orderNo: detail.orderNo,
                occurredAt: detail.createdAt,
                remark: detail.remark,
              )
            : PayBillResult.success(
                amountPoints: amount,
                account: detail.account,
                serviceType: detail.serviceType,
                productLabel: detail.productName,
                speed: detail.productSpeed,
                transactionId: transactionId,
                orderNo: detail.orderNo,
                occurredAt: detail.createdAt,
                remark: detail.remark,
              );
    final route = review
        ? RouteNames.payBillReview
        : processing
            ? RouteNames.payBillPending
            : RouteNames.payBillSuccess;
    await context.pushNamed(
      route,
      extra: result,
      queryParameters: processing || review
          ? const {}
          : const {'hideDone': '1'},
    );
    return;
  }

  if (type == 'refund' || type == 'adjustment' || type == 'adjust') {
    await context.pushNamed(
      RouteNames.walletLedgerDetail,
      extra: WalletLedgerResult(
        kind: type == 'refund'
            ? WalletLedgerKind.refund
            : WalletLedgerKind.adjustment,
        amountPoints: amount,
        transactionId: transactionId,
        orderNo: detail.orderNo,
        occurredAt: detail.createdAt,
        remark: detail.remark,
      ),
      queryParameters: const {'hideDone': '1'},
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item, this.onTap});

  final HistoryModel item;
  final VoidCallback? onTap;

  String get _type => item.type.toLowerCase();

  bool get _isCredit =>
      item.isCredit ||
      (!item.isDebit && (_type == 'topup' || _type == 'refund'));

  bool get _isRefundOrAdjust =>
      _type == 'refund' || _type == 'adjustment' || _type == 'adjust';

  bool get _isPackage => _type == 'wifi_package';

  bool get _isBill => _type == 'ftth_bill' || _type == 'cg_bill';

  bool get _isTopUp => _type == 'topup';

  String get _status => item.status.toLowerCase();

  bool get _isFail =>
      (_isPackage || _isBill || _isTopUp) && _status == 'failed';

  bool get _isReview =>
      (_isPackage || _isBill || _isTopUp) && _status == 'review';

  bool get _isProcessing =>
      (_isPackage || _isBill || _isTopUp) &&
      !_isFail &&
      !_isReview &&
      PayBillResult.isPendingStatus(item.status);

  bool get _isSuccess =>
      (_isPackage || _isBill || _isTopUp) && _status == 'completed';

  bool get _useDetailedLayout =>
      _isPackage || _isBill || _isRefundOrAdjust || _isTopUp;

  String get _asset {
    if (_isFail) return QuickActionIconChip.failAsset;
    if (_isReview) return QuickActionIconChip.reviewAsset;
    if (_isProcessing) return QuickActionIconChip.processingAsset;
    return switch (_type) {
      'topup' => QuickActionIconChip.topUpHistoryAsset,
      'wifi_package' || 'ftth_bill' || 'cg_bill' =>
        QuickActionIconChip.billAsset,
      'refund' || 'adjustment' || 'adjust' =>
        QuickActionIconChip.refundAsset,
      _ => QuickActionIconChip.historyAsset,
    };
  }

  bool get _usesSuccessChip =>
      (_isTopUp || _isBill || _isPackage) &&
      !_isFail &&
      !_isReview &&
      !_isProcessing;

  Color get _iconBackground {
    if (_isFail) return QuickActionIconChip.failSoft;
    if (_isReview) return QuickActionIconChip.reviewSoft;
    if (_isProcessing) return QuickActionIconChip.processingSoft;
    if (_usesSuccessChip) return QuickActionIconChip.successSoft;
    return switch (_type) {
      'topup' => QuickActionIconChip.topUpSoft,
      'wifi_package' || 'ftth_bill' || 'cg_bill' =>
        QuickActionIconChip.billSoft,
      'refund' || 'adjustment' || 'adjust' =>
        AppColors.primaryLight,
      _ => QuickActionIconChip.historySoft,
    };
  }

  Color? get _iconTint {
    if (_isFail) return QuickActionIconChip.failAccent;
    if (_isReview) return QuickActionIconChip.reviewAccent;
    if (_isProcessing) return QuickActionIconChip.processingAccent;
    if (_usesSuccessChip) return QuickActionIconChip.successAccent;
    if (_isTopUp || _isRefundOrAdjust) return AppColors.primary;
    return null;
  }

  String get _fallbackTitleKey => switch (_type) {
        'topup' => 'history.item_topup_title',
        'wifi_package' => 'history.item_package_title',
        'ftth_bill' || 'cg_bill' => 'history.item_bill_title',
        'refund' => MessageCodes.locKey(MessageCodes.wltRefunded),
        'adjustment' || 'adjust' =>
          MessageCodes.locKey(MessageCodes.wltAdjusted),
        _ => 'history.tab_all',
      };

  Color get _titleColor => AppColors.textPrimary;

  String? get _statusKey {
    if (!_useDetailedLayout) return null;
    return switch (_status) {
      'completed' => 'history.status_completed',
      'failed' => 'history.status_failed',
      'review' => 'history.status_review',
      _ => 'history.status_processing',
    };
  }

  Color get _statusColor {
    if (_isFail) return QuickActionIconChip.failAccent;
    if (_isReview) return QuickActionIconChip.reviewAccent;
    if (_isProcessing) return QuickActionIconChip.processingAccent;
    if (_isRefundOrAdjust || _isSuccess) {
      return QuickActionIconChip.successAccent;
    }
    return AppColors.warning;
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.locale;
    final title = _useDetailedLayout || item.titleCode.isEmpty
        ? _fallbackTitleKey.tr()
        : MessageCodes.locKey(item.titleCode).tr();
    final statusKey = _statusKey;
    final amount = item.amount == null
        ? '-'
        : '${_isCredit ? '+' : '-'}${NumberFormat('#,##0.0', 'en').format(item.amount)} ${'topup.pts'.tr()}';
    final date = formatHistoryCardDate(
      item.createdAt,
      todayLabel: 'history.today'.tr(),
      yesterdayLabel: 'history.yesterday'.tr(),
    );

    final titleStyle = AppTheme.english(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: _titleColor,
      height: locale.languageCode == 'my'
          ? AppTheme.lineHeightMyanmarSafe
          : 1.25,
    );
    final amountColor =
        _isCredit ? AppColors.success : const Color(0xFFD90000);

    return AppCard(
      onTap: onTap,
      elevated: false,
      bordered: false,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderRadius: AppStyle.borderRadiusListCard,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          QuickActionIconChip(
            asset: _asset,
            background: _iconBackground,
            tint: _iconTint,
            size: 42,
            iconSize: 24,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: titleStyle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      amount,
                      style: AppTheme.english(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: amountColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        date,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: AppTheme.english(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    if (statusKey != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        statusKey.tr(),
                        style: AppTheme.english(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: _statusColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
