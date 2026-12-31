import 'dart:async';
import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/push/in_app_notice.dart';
import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_theme/app_theme.dart';

/// In-app heads-up banner. iOS uses liquid glass; Android uses Material 3.
class GlassNotificationHost extends ConsumerStatefulWidget {
  const GlassNotificationHost({
    super.key,
    required this.child,
    required this.onTap,
  });

  final Widget child;
  final ValueChanged<InAppNotice> onTap;

  @override
  ConsumerState<GlassNotificationHost> createState() =>
      _GlassNotificationHostState();
}

class _GlassNotificationHostState extends ConsumerState<GlassNotificationHost>
    with SingleTickerProviderStateMixin {
  static const _visibleFor = Duration(seconds: 5);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final Animation<Offset> _slide = Tween(
    begin: const Offset(0, -1.1),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
  );

  InAppNotice? _notice;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notice = ref.read(inAppNoticeProvider);
      if (notice != null) _present(notice);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _present(InAppNotice notice) {
    HapticFeedback.lightImpact();
    setState(() => _notice = notice);
    _controller.forward(from: _controller.isDismissed ? 0 : _controller.value);
    _hideTimer?.cancel();
    _hideTimer = Timer(_visibleFor, _dismiss);
  }

  Future<void> _dismiss() async {
    _hideTimer?.cancel();
    await _controller.reverse();
    if (!mounted) return;
    setState(() => _notice = null);
    ref.read(inAppNoticeProvider.notifier).state = null;
  }

  void _handleTap() {
    final notice = _notice;
    _dismiss();
    if (notice != null) widget.onTap(notice);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<InAppNotice?>(inAppNoticeProvider, (previous, next) {
      if (next != null && next.id != previous?.id) _present(next);
    });

    final notice = _notice;
    final topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        widget.child,
        if (notice != null)
          Positioned(
            top: topInset + 6,
            left: 12,
            right: 12,
            child: SlideTransition(
              position: _slide,
              child: FadeTransition(
                opacity: _controller,
                child: GestureDetector(
                  onTap: _handleTap,
                  onVerticalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) < 0) _dismiss();
                  },
                  child: _HeadsUpBanner(notice: notice),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HeadsUpBanner extends StatelessWidget {
  const _HeadsUpBanner({required this.notice});

  final InAppNotice notice;

  @override
  Widget build(BuildContext context) {
    final isIos = Theme.of(context).platform == TargetPlatform.iOS;
    final body = notice.body?.trim();
    final hasBody = body != null && body.isNotEmpty;
    final content = isIos
        ? _BannerBody(
            notice: notice,
            body: hasBody ? body : null,
            timestamp: _bannerTimestamp(notice.receivedAt),
          )
        : _AndroidBannerBody(
            notice: notice,
            body: hasBody ? body : null,
            timestamp: _androidBannerTimestamp(notice.receivedAt),
          );

    return Semantics(
      liveRegion: true,
      button: true,
      label: [
        notice.title,
        if (hasBody) body,
        _bannerTimestamp(notice.receivedAt),
      ].join('. '),
      child:
          isIos ? _IosGlassCard(child: content) : _AndroidCard(child: content),
    );
  }
}

class _IosGlassCard extends StatelessWidget {
  const _IosGlassCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.12),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xCC1C1C22)
                  : Colors.white.withValues(alpha: 0.88),
              border: Border.all(
                color: Colors.white.withValues(alpha: isDark ? 0.22 : 0.7),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _AndroidCard extends StatelessWidget {
  const _AndroidCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final background = isDark ? scheme.surfaceContainerHigh : AppColors.surface;

    return Material(
      color: background,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: child,
    );
  }
}

class _BannerBody extends StatelessWidget {
  const _BannerBody({
    required this.notice,
    required this.body,
    required this.timestamp,
  });

  final InAppNotice notice;
  final String? body;
  final String timestamp;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppColors.textPrimary;
    final bodyColor = isDark ? const Color(0xFFE4E6EB) : AppColors.textPrimary;
    final timeColor = isDark ? const Color(0xFFB0B3B8) : AppColors.textMuted;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _BannerLogo(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notice.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.english(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      timestamp,
                      style: AppTheme.english(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: timeColor,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
                if (body != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    body!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.english(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: bodyColor,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AndroidBannerBody extends StatelessWidget {
  const _AndroidBannerBody({
    required this.notice,
    required this.body,
    required this.timestamp,
  });

  final InAppNotice notice;
  final String? body;
  final String timestamp;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : AppColors.textPrimary;
    final bodyColor = isDark ? const Color(0xFFE4E6EB) : AppColors.textPrimary;
    final metaColor = isDark ? const Color(0xFFB0B3B8) : AppColors.textMuted;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const _BannerLogo(size: 18, radius: 4),
              const SizedBox(width: 8),
              Text(
                'CG-NET',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.english(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: metaColor,
                  height: 1.2,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  timestamp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.english(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: metaColor,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const _BannerLogo(
                size: 16,
                radius: 4,
                logoKey: Key('notification_banner_status_icon'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            notice.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.english(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: titleColor,
              height: 1.25,
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 2),
            Text(
              body!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: bodyColor,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BannerLogo extends StatelessWidget {
  const _BannerLogo({
    this.size = 40,
    this.radius = 12,
    this.logoKey = const Key('notification_banner_logo'),
  });

  final double size;
  final double radius;
  final Key logoKey;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      key: logoKey,
      borderRadius: BorderRadius.circular(radius),
      child: ColoredBox(
        color: AppColors.surface,
        child: Image.asset(
          'assets/images/branding/app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

String _androidBannerTimestamp(DateTime receivedAt) {
  final local = receivedAt.toLocal();
  if (DateTime.now().difference(local).abs() < const Duration(minutes: 1)) {
    return 'common.just_now'.tr();
  }
  return _bannerTimestamp(receivedAt);
}

String _bannerTimestamp(DateTime receivedAt) {
  final local = receivedAt.toLocal();
  final now = DateTime.now();
  if (now.difference(local).abs() < const Duration(minutes: 1)) {
    return 'common.now'.tr();
  }
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  if (day == today) {
    return DateFormat('h:mm a').format(local);
  }
  return DateFormat('yyyy-MM-dd').format(local);
}
