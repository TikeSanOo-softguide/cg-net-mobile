import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:cg_net_mobile/core/utils/loading_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_logo/app_logo.dart';
import '../../../core/locale/app_locale_provider.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../data/launch_promo/launch_promo_repository.dart';
import 'splash_controller.dart';

/// Splash — logo, then titles word-by-word with metallic gold gradient.
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  static const _titleZhWords = ['晨光', '产电'];
  static const _titleMyWords = ['မိုင်းလား', 'ရောင်နီဦး', 'ကုမ္ပဏီ'];

  /// logo ~1.4s + titles ~2.4s
  static const _totalMs = 4000;

  late final AnimationController _controller;

  late final Animation<double> _logoOpacity;
  late final Animation<double> _logoScale;
  late final Animation<Offset> _logoSlide;

  late final Animation<double> _titleZhProgress;
  late final Animation<double> _titleMyProgress;
  late final Future<void> _startupAssetsFuture;
  bool _bootstrapStarted = false;

  @override
  void initState() {
    super.initState();
    _startupAssetsFuture = _prefetchStartupAssets(ref.read(appLocaleProvider));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LoadingHelper.hide();
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalMs),
    );

    // 0.00–0.28 logo
    _logoOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.22, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOutCubic),
      ),
    );
    _logoSlide = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOutCubic),
      ),
    );

    // 0.28–0.64 Chinese title word by word
    _titleZhProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.28, 0.64, curve: Curves.linear),
    );

    // 0.56–1.00 Myanmar title word by word
    _titleMyProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.56, 1.00, curve: Curves.linear),
    );

    _controller.forward();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        unawaited(_finishSplash());
      }
    });
  }

  Future<void> _finishSplash() async {
    if (_bootstrapStarted) return;
    _bootstrapStarted = true;
    await _startupAssetsFuture;
    if (!mounted) return;
    await ref.read(splashControllerProvider.notifier).bootstrap(context);
  }

  Future<void> _prefetchStartupAssets(String language) async {
    LaunchBannerAssets? assets;
    try {
      assets = await ref.read(launchBannerAssetsProvider(language).future);
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('[Splash] Launch asset fetch failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      return;
    }

    if (!mounted || assets == null) return;
    final imagePreloads = <Future<void>>[];
    final skipTimerPromo = assets.skipTimerPromo;
    if (skipTimerPromo != null) {
      imagePreloads.add(
        _precacheStartupImage(
          skipTimerPromo.image,
          localPath: skipTimerPromo.localPath,
        ),
      );
    }
    for (final advertisement in assets.activeAdvertisements) {
      imagePreloads.add(
        _precacheStartupImage(
          advertisement.image,
          localPath: advertisement.localPath,
        ),
      );
    }
    for (final banner in assets.homeBanners) {
      imagePreloads.add(
        _precacheStartupImage(banner.image, localPath: banner.localPath),
      );
    }
    await Future.wait(imagePreloads);
  }

  Future<void> _precacheStartupImage(
    String imageUrl, {
    String? localPath,
  }) async {
    try {
      if (localPath != null && localPath.isNotEmpty) {
        await precacheImage(FileImage(File(localPath)), context);
      } else {
        await precacheImage(NetworkImage(imageUrl), context);
      }
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('[Splash] Launch image preload failed: $imageUrl ($error)');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _wordProgress(Animation<double> animation, int index, int count) {
    final t = animation.value;
    final start = index / count;
    final end = (index + 1) / count;
    if (t <= start) return 0;
    if (t >= end) return 1;
    return ((t - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayImmersive.copyWith(
        systemNavigationBarColor: AppColors.primary,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(
          child: Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SlideTransition(
                        position: _logoSlide,
                        child: FadeTransition(
                          opacity: _logoOpacity,
                          child: ScaleTransition(
                            scale: _logoScale,
                            child: const AppLogo(
                              width: 100,
                              height: 65,
                              padding: 0,
                              borderRadius: 0,
                              backgroundColor: Colors.transparent,
                              showShadow: false,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: _WordRow(
                          words: _titleZhWords,
                          progressFor: (i) => _wordProgress(
                            _titleZhProgress,
                            i,
                            _titleZhWords.length,
                          ),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          wordGap: 6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: _WordRow(
                          words: _titleMyWords,
                          progressFor: (i) => _wordProgress(
                            _titleMyProgress,
                            i,
                            _titleMyWords.length,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          wordGap: 6,
                        ),
                      ),
                      Opacity(
                        opacity: _logoOpacity.value,
                        child: const Padding(
                          padding: EdgeInsets.only(top: 28),
                          child: _LiquidDots(),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _WordRow extends StatelessWidget {
  const _WordRow({
    required this.words,
    required this.progressFor,
    required this.fontSize,
    required this.fontWeight,
    this.letterSpacing,
    this.wordGap = 8,
  });

  final List<String> words;
  final double Function(int index) progressFor;
  final double fontSize;
  final FontWeight fontWeight;
  final double? letterSpacing;
  final double wordGap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < words.length; i++) ...[
          if (i > 0) SizedBox(width: wordGap),
          _GoldenWord(
            word: words[i],
            progress: progressFor(i),
            fontSize: fontSize,
            fontWeight: fontWeight,
            letterSpacing: letterSpacing,
          ),
        ],
      ],
    );
  }
}

class _GoldenWord extends StatelessWidget {
  const _GoldenWord({
    required this.word,
    required this.progress,
    required this.fontSize,
    required this.fontWeight,
    this.letterSpacing,
  });

  final String word;
  final double progress;
  final double fontSize;
  final FontWeight fontWeight;
  final double? letterSpacing;

  static const _goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFF6C8),
      Color(0xFFFFEE13),
      Color(0xFFD4AF37),
      Color(0xFFB8860B),
      Color(0xFFF3D774),
    ],
    stops: [0.0, 0.22, 0.48, 0.78, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final dy = (1 - progress) * 10;
    final scale = 0.88 + (0.12 * progress);

    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Transform.scale(
          scale: scale,
          child: ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => _goldGradient.createShader(bounds),
            child: Text(
              word,
              textAlign: TextAlign.center,
              style: AppTheme.english(
                fontSize: fontSize,
                fontWeight: fontWeight,
                color: Colors.white,
                letterSpacing: letterSpacing,
                height: 1.25,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidDots extends StatefulWidget {
  const _LiquidDots();

  @override
  State<_LiquidDots> createState() => _LiquidDotsState();
}

class _LiquidDotsState extends State<_LiquidDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _wave,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              _LiquidDot(progress: _wave.value, index: i),
            ],
          ],
        );
      },
    );
  }
}

class _LiquidDot extends StatelessWidget {
  const _LiquidDot({
    required this.progress,
    required this.index,
  });

  final double progress;
  final int index;

  @override
  Widget build(BuildContext context) {
    final phase = (progress - index * 0.18) % 1.0;
    final bounce = math.sin(phase * math.pi);
    final y = -11 * bounce;
    final scale = 0.7 + (0.42 * bounce);
    final squash = 1.0 - (0.28 * (1 - bounce));

    return Transform.translate(
      offset: Offset(0, y),
      child: Transform.scale(
        scaleX: scale / squash,
        scaleY: scale * squash,
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(5),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.28 * bounce),
                blurRadius: 8,
                spreadRadius: 1.2 * bounce,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
