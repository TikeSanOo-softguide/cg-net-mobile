import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../package_allowance.dart';

/// Pricing card: plan name, colored price + /Month, 4 features, wave + BUY NOW.
class LuxuryPackageCard extends StatelessWidget {
  const LuxuryPackageCard({
    super.key,
    this.title = '',
    required this.priceLabel,
    required this.periodLabel,
    required this.dataLabel,
    this.speedLabel = '',
    required this.onBuy,
    this.onTap,
    this.popular = false,
    this.footer,
    this.productId = '',
    this.lineLabel = '',
    this.accent,
    this.accentIndex = 0,
    this.compact = false,
    this.showBuyNow = true,
    this.showFeatures = true,
  });

  static const _planKeys = [
    'package.plan_basic',
    'package.plan_standard',
    'package.plan_premium',
  ];

  static Color accentAt(int index) => AppColors.primary;

  static String planName(int index) => _planKeys[index % 3].tr();

  static String monthStyle({int? months, bool isDay = false}) {
    if (isDay) return 'package.price_day'.tr();
    if (months != null && months > 1) {
      return 'package.price_months'.tr(namedArgs: {'count': '$months'});
    }
    return 'package.price_month'.tr();
  }

  final String title;
  final String priceLabel;
  final String periodLabel;
  final String dataLabel;
  final String speedLabel;
  final VoidCallback onBuy;
  final VoidCallback? onTap;
  final bool popular;
  final Widget? footer;
  final String productId;
  final String lineLabel;

  /// CMS template color. When null, brand primary is used.
  final Color? accent;
  final int accentIndex;
  final bool compact;
  final bool showBuyNow;
  final bool showFeatures;

  String get _name {
    if (title.trim().isNotEmpty) return title.trim();
    return planName(accentIndex);
  }

  List<String> get _facts {
    return [
      'package.feature_unlimited'.tr(),
      'package.feature_speed'.tr(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final accent = this.accent ?? accentAt(accentIndex);
    final radius = 8.0;
    final body = _CardBody(
      compact: compact,
      accent: accent,
      name: _name,
      amount: priceLabel.trim(),
      monthLabel: periodLabel.trim(),
      dataLabel: dataLabel.trim(),
      speedLabel: speedLabel.trim(),
      facts: showFeatures ? _facts : const [],
      onBuy: onBuy,
      showBuyNow: showBuyNow,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Material(
        color: AppColors.surface,
        elevation: 0,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap ?? onBuy,
          child: Column(
            mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (compact) Expanded(child: body) else body,
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: footer!,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardBody extends StatelessWidget {
  const _CardBody({
    required this.compact,
    required this.accent,
    required this.name,
    required this.amount,
    required this.monthLabel,
    required this.dataLabel,
    this.speedLabel = '',
    required this.facts,
    required this.onBuy,
    required this.showBuyNow,
  });

  final bool compact;
  final Color accent;
  final String name;
  final String amount;
  final String monthLabel;
  final String dataLabel;
  final String speedLabel;
  final List<String> facts;
  final VoidCallback onBuy;
  final bool showBuyNow;

  PackageAllowance? get _allowance => PackageAllowance.forProduct(
        totalData: dataLabel,
        speed: speedLabel,
      );

  @override
  Widget build(BuildContext context) {
    final allowance = _allowance;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _CornerWavePainter(color: accent),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 20,
            facts.isEmpty ? 18 : (compact ? 24 : 30),
            compact ? 14 : 20,
            facts.isEmpty ? 22 : (compact ? 30 : 42),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.english(
                        fontSize: compact ? 12 : 16,
                        fontWeight: FontWeight.w600,
                        color: accent,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: compact ? 10 : 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      amount,
                      maxLines: 1,
                      style: AppTheme.english(
                        fontSize: compact ? 36 : 46,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        height: 1,
                        letterSpacing: -0.8,
                      ),
                    ),
                    if (monthLabel.isNotEmpty)
                      Text(
                        monthLabel.startsWith('/')
                            ? monthLabel
                            : '/$monthLabel',
                        maxLines: 1,
                        style: AppTheme.english(
                          fontSize: compact ? 13 : 16,
                          fontWeight: FontWeight.w600,
                          color: accent,
                          height: 1,
                        ),
                      ),
                  ],
                ),
              ),
              if (allowance != null) ...[
                SizedBox(height: facts.isEmpty ? 12 : (compact ? 18 : 22)),
                Center(
                  child: _SpeedBadge(
                    compact: compact,
                    accent: accent,
                    value: allowance.value,
                    unit: allowance.unit,
                  ),
                ),
              ],
              if (facts.isNotEmpty) ...[
                SizedBox(height: compact ? 20 : 24),
                for (var i = 0; i < facts.length; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          facts[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.english(
                            fontSize: compact ? 12 : 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF6B7280),
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
        if (showBuyNow)
          Positioned(
            right: compact ? 10 : 16,
            bottom: compact ? 10 : 14,
            child: GestureDetector(
              onTap: onBuy,
              child: Text(
                'home.buy_now'.tr().toUpperCase(),
                style: AppTheme.english(
                  fontSize: compact ? 10 : 12,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.7,
                  height: 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SpeedBadge extends StatelessWidget {
  const _SpeedBadge({
    required this.compact,
    required this.accent,
    required this.value,
    required this.unit,
  });

  final bool compact;
  final Color accent;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        color: accent.withValues(alpha: 0.4),
        radius: 6,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16,
          vertical: compact ? 6 : 8,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                maxLines: 1,
                style: AppTheme.english(
                  fontSize: compact ? 22 : 28,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  height: 1,
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  unit,
                  maxLines: 1,
                  style: AppTheme.english(
                    fontSize: compact ? 12 : 14,
                    fontWeight: FontWeight.w700,
                    color: accent,
                    height: 1,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius - 0.5),
        ),
      );
    canvas.drawPath(_dashed(path), paint);
  }

  Path _dashed(Path source) {
    const dash = 4.0;
    const gap = 3.0;
    final result = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        result.addPath(metric.extractPath(distance, end), Offset.zero);
        distance = end + gap;
      }
    }
    return result;
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

class _CornerWavePainter extends CustomPainter {
  const _CornerWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.18, size.height)
      ..arcToPoint(
        Offset(size.width, size.height * 0.48),
        radius: Radius.elliptical(size.width * 0.92, size.height * 0.58),
        clockwise: false,
      )
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topRight,
          colors: [
            color,
            Color.lerp(color, Colors.white, 0.12) ?? color,
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _CornerWavePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
