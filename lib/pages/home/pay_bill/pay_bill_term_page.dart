import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_spinner/app_spinner.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/date_time_format.dart';
import '../../../data/pay_bill/pay_bill_repository.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';
import '../../requests/installation_application/installation_plan_catalog.dart';
import 'pay_bill_ticket.dart';

List<InstallationApplicationOption> matchingPayBillProducts({
  required List<InstallationApplicationOption> products,
  required String productLine,
  required String productSpeed,
}) {
  final line = productLine.trim();
  final speed = productSpeed.trim();
  final speedMbps = _speedMbps(speed);
  return products
      .where((product) => providerLineOf(product) == line)
      .where((product) {
    final productSpeedValue = (product.productSpeed ?? '').trim();
    if (speed.isNotEmpty && productSpeedValue == speed) return true;
    if (speedMbps > 0 && productSpeedMbps(product) == speedMbps) {
      return true;
    }
    return false;
  }).toList(growable: false);
}

int payBillSpeedMbps(String productSpeed) => _speedMbps(productSpeed);

int _speedMbps(String productSpeed) {
  final match = RegExp(r'\d+').firstMatch(productSpeed);
  return int.tryParse(match?.group(0) ?? '') ?? 0;
}

class PayBillTermSheet extends StatelessWidget {
  const PayBillTermSheet({
    super.key,
    required this.quote,
    required this.packages,
    required this.loading,
    required this.failed,
    this.error,
    required this.onRetry,
    required this.onSelectCycle,
  });

  final PayBillQuote quote;
  final List<InstallationApplicationOption> packages;
  final bool loading;
  final bool failed;
  final Object? error;
  final VoidCallback onRetry;
  final ValueChanged<int> onSelectCycle;

  @override
  Widget build(BuildContext context) {
    final speedMbps = payBillSpeedMbps(quote.productSpeed);
    final line = quote.productLine.trim();
    final localizedLine = quote.productLineFor(context.locale.languageCode);
    final cycles = line.isEmpty || speedMbps <= 0
        ? const <int>[]
        : availableCycles(packages, line, speedMbps);
    final plan = localizedLine.isNotEmpty ? localizedLine : quote.productName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PayBillTicket(
          label: 'home.pay_bill_outstanding'.tr(),
          amount: quote.outstandingAmount,
          children: [
            payBillDetailLine(
              'home.pay_bill_service'.tr(),
              quote.serviceType,
            ),
            payBillDetailLine(
              'home.pay_bill_account_number'.tr(),
              quote.account,
            ),
            payBillDetailLine(
              'home.pay_bill_account_name'.tr(),
              quote.customerName,
            ),
            payBillDetailLine('home.pay_bill_plan'.tr(), plan),
            payBillDetailLine(
              'home.pay_bill_speed'.tr(),
              quote.productSpeed,
            ),
            payBillDetailLine(
              'home.pay_bill_end_time'.tr(),
              formatReceiptDateTimeText(quote.endTime),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppCard(
          elevated: false,
          bordered: false,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          borderRadius: AppStyle.borderRadiusListCard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'installationApplication.billing_period'.tr(),
                style: AppTheme.english(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: AppSpinner(size: 28, color: AppColors.primary),
                  ),
                )
              else if (failed)
                Center(
                  child: isOfflineError(error)
                      ? OfflineEmptyState(
                          scrollable: false,
                          onRetry: onRetry,
                        )
                      : isServerUnavailableError(error)
                          ? ServerUnavailableEmptyState(
                              scrollable: false,
                              recoveryKey: 'pay-bill-terms',
                              onRetry: onRetry,
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'common.error'.tr(),
                                  style: AppTheme.body(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                OfflineRetryButton(onPressed: onRetry),
                              ],
                            ),
                )
              else if (cycles.isEmpty)
                Text(
                  'installationApplication.no_matching_packages'.tr(),
                  style: AppTheme.body(color: AppColors.textMuted),
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < cycles.length; i++) ...[
                      if (i > 0) const SizedBox(height: 2),
                      _TermOptionCard(
                        selected: cycles[i] == quote.monthCycle,
                        period: payBillPeriodLabel(
                          cycles[i],
                          cycleUnitFor(
                            products: packages,
                            productLine: line,
                            speedMbps: speedMbps,
                            monthCycle: cycles[i],
                          ),
                        ),
                        amount: matchedProduct(
                              products: packages,
                              productLine: line,
                              speedMbps: speedMbps,
                              monthCycle: cycles[i],
                            )?.productPrice ??
                            quote.outstandingAmount,
                        onTap: () => onSelectCycle(cycles[i]),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TermOptionCard extends StatelessWidget {
  const _TermOptionCard({
    required this.selected,
    required this.period,
    required this.amount,
    required this.onTap,
  });

  final bool selected;
  final String period;
  final num amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppStyle.borderRadiusListCard,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  period,
                  style: AppTheme.english(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                NumberFormat('#,##0.0', 'en').format(amount),
                style: AppTheme.english(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'topup.pts'.tr(),
                style: AppTheme.english(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              _SelectMark(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectMark extends StatelessWidget {
  const _SelectMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.paperBorder,
          width: 1,
        ),
      ),
      child: selected
          ? const Icon(
              LucideIcons.check,
              size: 10,
              color: AppColors.onPrimary,
            )
          : null,
    );
  }
}
