import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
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
import '../pay_bill/pay_bill_result.dart';

final serviceHistoryOfflineProvider = StateProvider<bool>((ref) => false);

final serviceHistoryProvider =
    FutureProvider.autoDispose<List<HistoryModel>>((ref) async {
  final repository = ref.watch(historyRepositoryProvider);
  var active = true;
  ref.onDispose(() => active = false);
  try {
    final items = await repository.fetchService();
    if (active) {
      ref.read(serviceHistoryOfflineProvider.notifier).state = false;
    }
    return items;
  } catch (error) {
    if (!isOfflineError(error)) rethrow;
    final cached = repository.readCachedServiceHistory();
    if (cached == null) rethrow;
    if (active) {
      ref.read(serviceHistoryOfflineProvider.notifier).state = true;
    }
    return cached;
  }
});

class ServiceHistoryPage extends ConsumerWidget {
  const ServiceHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final history = ref.watch(serviceHistoryProvider);
    final items = history.valueOrNull;
    final showSkeleton = !history.hasValue && history.isLoading;
    final failure = history.error;

    return AppCurvedScaffold(
      key: ValueKey('service-history-$locale'),
      title: Text('home.service_history'.tr()),
      showBack: true,
      onBack: () => context.pop(),
      body: showSkeleton
          ? const ServiceHistoryListSkeleton()
          : AppRefreshIndicator(
              color: AppColors.primary,
              recoveryKey: 'service-history',
              onRefresh: () async {
                ref.read(serviceHistoryOfflineProvider.notifier).state = false;
                ref.invalidate(serviceHistoryProvider);
                try {
                  await ref.read(serviceHistoryProvider.future);
                } catch (_) {}
              },
              child: items == null
                  ? _pullableFill(
                      isUnreachableError(failure)
                          ? OfflineEmptyState(
                              scrollable: false,
                              onRetry: () {
                                armOfflineRetry(
                                  recovery: ref.read(
                                    networkRecoveryControllerProvider,
                                  ),
                                  key: 'service-history-reload',
                                  reload: () async {
                                    ref.invalidate(serviceHistoryProvider);
                                    try {
                                      await ref.read(
                                        serviceHistoryProvider.future,
                                      );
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
                          : isServerUnavailableError(failure)
                          ? ServerUnavailableEmptyState(
                              scrollable: false,
                              recoveryKey: 'service-history',
                              onRetry: () {
                                ref.invalidate(serviceHistoryProvider);
                              },
                            )
                          : EmptyState(
                              iconAsset: QuickActionIconChip.billAsset,
                              iconBackground: QuickActionIconChip.billSoft,
                              title: 'common.error'.tr(),
                              message: apiErrorText(failure ?? 'common.error'),
                              actionLabel: 'common.retry'.tr(),
                              onAction: () {
                                ref.invalidate(serviceHistoryProvider);
                              },
                            ),
                    )
                  : items.isEmpty
                      ? const _ServiceHistoryEmpty()
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            12,
                            16,
                            AppStyle.listPaddingBottom,
                          ),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 2),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return _ServiceHistoryRow(
                              item: item,
                              onTap: () => _openDetail(context, ref, item),
                            );
                          },
                        ),
            ),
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

  Future<void> _openDetail(
    BuildContext context,
    WidgetRef ref,
    HistoryModel item,
  ) async {
    var detail = item;
    try {
      if (item.id.isNotEmpty) {
        detail =
            await ref.read(historyRepositoryProvider).fetchServiceById(item.id);
      }
    } catch (_) {}
    if (!context.mounted) return;

    final status = detail.status;
    final review = PayBillResult.isReviewStatus(status);
    final processing = PayBillResult.isProcessingStatus(status);
    final amount = detail.amount?.round() ?? 0;
    final result = review
        ? PayBillResult.review(
            amountPoints: amount,
            account: detail.account,
            serviceType: detail.serviceType,
            productLabel: detail.productName,
            speed: detail.productSpeed,
            transactionId: detail.transactionNo ?? '',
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
                transactionId: detail.transactionNo ?? '',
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
                transactionId: detail.transactionNo ?? '',
                orderNo: detail.orderNo,
                occurredAt: detail.createdAt,
                remark: detail.remark,
              );

    await context.pushNamed(
      review
          ? RouteNames.payBillReview
          : processing
              ? RouteNames.payBillPending
              : RouteNames.payBillSuccess,
      extra: result,
      queryParameters: processing || review
          ? const {}
          : const {'hideDone': '1'},
    );
  }
}

class _ServiceHistoryEmpty extends StatelessWidget {
  const _ServiceHistoryEmpty();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppStyle.spaceLg),
      children: [
        AppCard(
          elevated: false,
          bordered: false,
          padding: const EdgeInsets.all(AppStyle.spaceXxl),
          borderRadius: AppStyle.borderRadiusListCard,
          child: Column(
            children: [
              ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  Color(0xFF7C3AED),
                  BlendMode.srcIn,
                ),
                child: Image.asset(
                  'assets/images/services/history.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
              const SizedBox(height: AppStyle.spaceMd),
              Text(
                'history.empty_title'.tr(),
                style: AppTheme.sectionTitle(color: AppColors.primary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppStyle.spaceXs),
              Text(
                'history.empty_body'.tr(),
                textAlign: TextAlign.center,
                style: AppTheme.bodySecondary(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ServiceHistoryRow extends StatelessWidget {
  const _ServiceHistoryRow({
    required this.item,
    required this.onTap,
  });

  final HistoryModel item;
  final VoidCallback onTap;

  String get _status => item.status.toLowerCase();

  bool get _isFail => _status == 'failed';

  bool get _isReview => _status == 'review';

  bool get _isProcessing =>
      !_isFail && !_isReview && PayBillResult.isPendingStatus(item.status);

  bool get _isSuccess => _status == 'completed';

  String get _asset {
    if (_isFail) return QuickActionIconChip.failAsset;
    if (_isReview) return QuickActionIconChip.reviewAsset;
    if (_isProcessing) return QuickActionIconChip.processingAsset;
    return QuickActionIconChip.billAsset;
  }

  Color get _iconBackground {
    if (_isFail) return QuickActionIconChip.failSoft;
    if (_isReview) return QuickActionIconChip.reviewSoft;
    if (_isProcessing) return QuickActionIconChip.processingSoft;
    return QuickActionIconChip.billSoft;
  }

  Color? get _iconTint {
    if (_isFail) return QuickActionIconChip.failAccent;
    if (_isReview) return QuickActionIconChip.reviewAccent;
    if (_isProcessing) return QuickActionIconChip.processingAccent;
    return null;
  }

  String get _titleKey => _isFail
      ? MessageCodes.locKey(MessageCodes.ftthRefunded)
      : _isReview
          ? MessageCodes.locKey(MessageCodes.ftthManualReview)
          : _isProcessing
              ? MessageCodes.locKey(MessageCodes.ftthProcessing)
              : MessageCodes.locKey(MessageCodes.ftthPaid);

  String get _bodyKey => _isFail
      ? MessageCodes.locKeyBody(MessageCodes.ftthRefunded)
      : _isReview
          ? MessageCodes.locKeyBody(MessageCodes.ftthManualReview)
          : _isProcessing
              ? MessageCodes.locKeyBody(MessageCodes.ftthProcessing)
              : MessageCodes.locKeyBody(MessageCodes.ftthPaid);

  Color get _titleColor {
    if (_isFail) return QuickActionIconChip.failAccent;
    if (_isReview) return QuickActionIconChip.reviewAccent;
    if (_isProcessing) return QuickActionIconChip.processingAccent;
    if (_isSuccess) return AppColors.success;
    return AppColors.primary;
  }

  String get _statusKey => switch (_status) {
        'completed' => 'history.status_completed',
        'failed' => 'history.status_failed',
        'review' => 'history.status_review',
        _ => 'history.status_processing',
      };

  Color get _statusColor {
    if (_isFail) return QuickActionIconChip.failAccent;
    if (_isReview) return QuickActionIconChip.reviewAccent;
    if (_isProcessing) return QuickActionIconChip.processingAccent;
    if (_isSuccess) return AppColors.success;
    return AppColors.warning;
  }

  Color get _statusFill {
    if (_isFail) return QuickActionIconChip.failSoft;
    if (_isReview) return QuickActionIconChip.reviewSoft;
    if (_isProcessing) return QuickActionIconChip.processingSoft;
    if (_isSuccess) return const Color(0xFFE5F4EC);
    return const Color(0xFFFFF1E0);
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.locale;
    final amount = item.amount == null
        ? '-'
        : '-${NumberFormat('#,##0.0', 'en').format(item.amount)} ${'topup.pts'.tr()}';
    final date = formatHistoryCardDate(
      item.createdAt,
      todayLabel: 'history.today'.tr(),
      yesterdayLabel: 'history.yesterday'.tr(),
    );

    return AppCard(
      onTap: onTap,
      elevated: false,
      bordered: false,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      borderRadius: AppStyle.borderRadiusListCard,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          QuickActionIconChip(
            asset: _asset,
            background: _iconBackground,
            tint: _iconTint,
            size: 38,
            iconSize: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        _titleKey.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.english(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _titleColor,
                          height: locale.languageCode == 'my'
                              ? AppTheme.lineHeightMyanmarSafe
                              : 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      amount,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.english(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFD90000),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  _firstSentence(_bodyKey.tr()),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                    height: locale.languageCode == 'my'
                        ? AppTheme.lineHeightMyanmarSafe
                        : 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        date,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.english(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _statusFill,
                        borderRadius: AppStyle.borderRadiusStatusChip,
                      ),
                      child: Text(
                        _statusKey.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.english(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: _statusColor,
                        ),
                      ),
                    ),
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

String _firstSentence(String text) {
  final value = text.trim();
  if (value.isEmpty) return value;
  final stop = RegExp(r'^.*?[.။。]').firstMatch(value);
  if (stop != null) return stop.group(0)!.trim();
  final comma = RegExp(r'^.*?[，,]').firstMatch(value);
  if (comma != null) {
    return comma.group(0)!.replaceAll(RegExp('[，,]\$'), '').trim();
  }
  return value;
}
