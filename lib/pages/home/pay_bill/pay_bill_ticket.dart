import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../components/app_card/app_card.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/date_time_format.dart';
import '../../../data/pay_bill/pay_bill_repository.dart';

class PayBillTicket extends StatelessWidget {
  const PayBillTicket({
    super.key,
    required this.label,
    required this.amount,
    required this.children,
    this.compact = false,
  });

  final String label;
  final num amount;
  final List<Widget> children;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: false,
      bordered: false,
      padding: EdgeInsets.zero,
      borderRadius: AppStyle.borderRadiusListCard,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      NumberFormat('#,##0.0', 'en').format(amount),
                      style: AppTheme.amount(color: AppColors.primary),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'topup.pts'.tr(),
                      style: AppTheme.english(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _PayBillTicketPerforation(compact: compact),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, compact ? 10 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _PayBillTicketPerforation extends StatelessWidget {
  const _PayBillTicketPerforation({this.compact = false});

  final bool compact;

  static const _notch = 8.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : 16),
      child: SizedBox(
        height: _notch * 2,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _PayBillDashLinePainter()),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-_notch, 0),
                child: const _PayBillTicketNotch(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Transform.translate(
                offset: const Offset(_notch, 0),
                child: const _PayBillTicketNotch(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayBillTicketNotch extends StatelessWidget {
  const _PayBillTicketNotch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _PayBillTicketPerforation._notch * 2,
      height: _PayBillTicketPerforation._notch * 2,
      decoration: const BoxDecoration(
        color: AppColors.background,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _PayBillDashLinePainter extends CustomPainter {
  const _PayBillDashLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.paperBorder
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const dash = 4.0;
    const gap = 3.0;
    const inset = 18.0;
    var x = inset;
    final y = size.height / 2;
    final end = size.width - inset;
    while (x < end) {
      final next = (x + dash).clamp(x, end);
      canvas.drawLine(Offset(x, y), Offset(next, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String payBillPeriodLabel(int cycle, String unit) {
  final isDay = unit.contains('天');
  if (isDay) {
    return cycle == 1
        ? 'installationApplication.period_day_1'.tr()
        : 'installationApplication.period_day_n'.tr(
            namedArgs: {'count': '$cycle'},
          );
  }
  if (cycle == 1) return 'installationApplication.period_1'.tr();
  return 'installationApplication.period_n'.tr(
    namedArgs: {'count': '$cycle'},
  );
}

String payBillDurationLabel(PayBillQuote quote) {
  if (quote.monthCycle > 0) {
    return payBillPeriodLabel(quote.monthCycle, quote.monthCycleUnit);
  }
  final duration = quote.duration.trim();
  return duration.isEmpty ? '—' : duration;
}

List<Widget> payBillAccountLines(
  BuildContext context,
  PayBillQuote quote, {
  bool emphasizeDuration = false,
  bool compact = false,
}) {
  final localizedProductLine =
      quote.productLineFor(context.locale.languageCode);
  final plan = localizedProductLine.isNotEmpty
      ? localizedProductLine
      : quote.productName;
  return [
    payBillDetailLine(
      'home.pay_bill_service'.tr(),
      quote.serviceType,
      compact: compact,
    ),
    payBillDetailLine(
      'home.pay_bill_account_number'.tr(),
      quote.account,
      compact: compact,
      emphasize: compact,
    ),
    payBillDetailLine(
      'home.pay_bill_account_name'.tr(),
      quote.customerName,
      compact: compact,
      emphasize: compact,
    ),
    payBillDetailLine('home.pay_bill_plan'.tr(), plan, compact: compact),
    payBillDetailLine(
      'home.pay_bill_speed'.tr(),
      quote.productSpeed,
      compact: compact,
    ),
    payBillDetailLine(
      'home.pay_bill_duration'.tr(),
      payBillDurationLabel(quote),
      emphasize: emphasizeDuration,
      compact: compact,
    ),
    payBillDetailLine(
      'home.pay_bill_end_time'.tr(),
      formatReceiptDateTimeText(quote.endTime),
      compact: compact,
    ),
  ];
}

Widget payBillDetailLine(
  String label,
  String value, {
  bool emphasize = false,
  bool compact = false,
}) {
  final shown = value.trim().isEmpty ? '—' : value.trim();
  return Padding(
    padding: EdgeInsets.only(bottom: compact ? 8 : 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            style: AppTheme.english(
              fontSize: compact ? 12 : 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textMuted,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: Text(
            shown,
            textAlign: TextAlign.right,
            style: AppTheme.english(
              fontSize: compact ? 13 : 14,
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              color: emphasize && !compact
                  ? AppColors.primary
                  : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );
}
