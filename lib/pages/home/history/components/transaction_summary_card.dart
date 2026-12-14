import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors/app_colors.dart';
import '../../../../core/theme/app_style/app_style.dart';
import '../../../../core/theme/app_theme/app_theme.dart';

/// Taller primary-colored totals strip for History.
class TransactionSummaryCard extends StatelessWidget {
  const TransactionSummaryCard({
    super.key,
    required this.title,
    required this.receivedLabel,
    required this.spentLabel,
    required this.countLabel,
    required this.receivedAmount,
    required this.spentAmount,
  });

  static const double minHeight = 112;
  static const Key surfaceKey = Key('history-transaction-summary');

  final String title;
  final String receivedLabel;
  final String spentLabel;
  final String countLabel;
  final int receivedAmount;
  final int spentAmount;

  String _pts(int amount, {required bool credit}) {
    final value = NumberFormat('#,##0').format(amount);
    return '${credit ? '+' : '-'}$value Pts';
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: surfaceKey,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: AppStyle.borderRadiusMd,
        border: Border.all(
          color: AppColors.onPrimary.withValues(alpha: 0.12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SizedBox(
        height: minHeight,
        child: ClipRRect(
          borderRadius: AppStyle.borderRadiusMd,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ColoredBox(
                color: AppColors.accent,
                child: SizedBox(width: 4),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.english(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onPrimary
                                    .withValues(alpha: 0.82),
                                letterSpacing: 0.6,
                                height: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            countLabel,
                            style: AppTheme.english(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.onPrimary
                                  .withValues(alpha: 0.78),
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _Metric(
                              label: receivedLabel,
                              value: _pts(receivedAmount, credit: true),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 36,
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            color: AppColors.onPrimary.withValues(alpha: 0.16),
                          ),
                          Expanded(
                            child: _Metric(
                              label: spentLabel,
                              value: _pts(spentAmount, credit: false),
                              alignEnd: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final cross =
        alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;

    return Column(
      crossAxisAlignment: cross,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.english(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.onPrimary.withValues(alpha: 0.72),
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.english(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.onPrimary,
            letterSpacing: -0.3,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}
