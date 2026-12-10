import 'dart:async';
import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/push/in_app_notice.dart';
import '../../core/theme/app_colors/app_colors.dart';
import '../../core/theme/app_theme/app_theme.dart';

/// Compact in-app heads-up — small logo, clear card, one-line copy.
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
    final body = notice.body?.trim();
    final hasBody = body != null && body.isNotEmpty;

    return Semantics(
      liveRegion: true,
      button: true,
      label: [notice.title, if (hasBody) body].join('. '),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: ColoredBox(
              color: Colors.white.withValues(alpha: 0.94),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/branding/app_icon.png',
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'app_name'.tr(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.english(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                              height: 1.1,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            notice.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.english(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                              height: 1.2,
                              letterSpacing: 0,
                            ),
                          ),
                          if (hasBody)
                            Text(
                              body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.english(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: AppColors.textSecondary,
                                height: 1.25,
                                letterSpacing: 0,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
