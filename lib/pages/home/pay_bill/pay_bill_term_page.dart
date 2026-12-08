import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/app_choice_chip/app_choice_chip.dart';
import '../../../components/app_spinner/app_spinner.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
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
      })
      .toList(growable: false);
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
    required this.onRetry,
    required this.onSelectCycle,
  });

  final PayBillQuote quote;
  final List<InstallationApplicationOption> packages;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;
  final ValueChanged<int> onSelectCycle;

  @override
  Widget build(BuildContext context) {
    final speedMbps = payBillSpeedMbps(quote.productSpeed);
    final cycles = quote.productLine.trim().isEmpty || speedMbps <= 0
        ? const <int>[]
        : availableCycles(packages, quote.productLine.trim(), speedMbps);
    return PayBillTicket(
      label: 'home.pay_bill_outstanding'.tr(),
      amount: quote.outstandingAmount,
      children: [
          _label('installationApplication.network_provider'.tr()),
          const SizedBox(height: AppStyle.spaceSm),
          Text(
            quote.productLine.trim().isEmpty ? '—' : quote.productLine.trim(),
            style: AppTheme.english(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppStyle.spaceXl),
          _label('installationApplication.internet_speed'.tr()),
          const SizedBox(height: AppStyle.spaceSm),
          Text(
            quote.productSpeed.trim().isEmpty
                ? '—'
                : 'installationApplication.speed_mbps'.tr(
                    namedArgs: {
                      'speed': '${speedMbps > 0 ? speedMbps : quote.productSpeed}',
                    },
                  ),
            style: AppTheme.english(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppStyle.spaceXl),
          _label('installationApplication.billing_period'.tr()),
          const SizedBox(height: AppStyle.spaceSm),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppStyle.spaceXl),
              child: Center(
                child: AppSpinner(size: 28, color: AppColors.primary),
              ),
            )
          else if (failed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Center(child: OfflineRetryButton(onPressed: onRetry)),
            )
          else if (cycles.isEmpty)
            Text(
              'installationApplication.no_matching_packages'.tr(),
              style: AppTheme.body(color: AppColors.textMuted),
            )
          else
            AppChoiceGrid(
              columns: cycles.length >= 3 ? 3 : cycles.length,
              children: [
                for (final cycle in cycles)
                  AppChoiceChip(
                    label: payBillPeriodLabel(
                      cycle,
                      cycleUnitFor(
                        products: packages,
                        productLine: quote.productLine.trim(),
                        speedMbps: speedMbps,
                        monthCycle: cycle,
                      ),
                    ),
                    selected: cycle == quote.monthCycle,
                    onTap: () => onSelectCycle(cycle),
                  ),
              ],
            ),
      ],
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: AppTheme.english(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textMuted,
      ),
    );
  }
}
