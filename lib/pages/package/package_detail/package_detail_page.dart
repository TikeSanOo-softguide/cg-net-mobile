import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/processing_status/processing_status.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../components/empty_state/empty_state.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/page_skeletons/package_skeletons.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/network/idempotency_key.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/router/route_names/route_names.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../data/package/package_buy_repository.dart';
import '../../../data/profile/profile_repository.dart';
import '../../profile/profile/profile_controller.dart';
import '../package_allowance.dart';
import '../package_color.dart';
import '../package_list/package_catalog.dart';
import '../package_list/package_list_controller.dart';
import '../../requests/installation_application/installation_form_launch.dart';
import 'package_buy_confirm_drawer.dart';
import 'package_buy_result.dart';

/// Package detail — plan card, description, features, then buy.
class PackageDetailPage extends ConsumerStatefulWidget {
  const PackageDetailPage({
    super.key,
    required this.packageId,
    this.catalog,
  });

  final String packageId;
  final String? catalog;

  @override
  ConsumerState<PackageDetailPage> createState() => _PackageDetailPageState();
}

class _PackageDetailPageState extends ConsumerState<PackageDetailPage> {
  bool _submitting = false;
  bool _processingOpen = false;

  /// One key per purchase on this page. Retries reuse it so a lost response
  /// cannot charge the wallet twice. A new package opens a new page.
  String? _buyKey;

  Future<void> _showProcessing() async {
    if (_processingOpen) return;
    _processingOpen = true;
    final opened = Completer<void>();
    unawaited(
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierColor: const Color(0x6B000000),
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (ctx, animation, secondaryAnimation) {
          if (!opened.isCompleted) opened.complete();
          return Center(
            child: ProcessingStatus(
              label: 'common.processing'.tr(),
            ),
          );
        },
        transitionBuilder: (ctx, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
              child: child,
            ),
          );
        },
      ).whenComplete(() {
        _processingOpen = false;
      }),
    );
    await opened.future;
  }

  _PackageDetailViewData? _resolveViewData(PackageListState state) {
    final match = state.find(widget.packageId, catalog: widget.catalog);
    if (match == null) return null;
    final model = match.model;
    final locale = context.locale.languageCode;

    final cycle = [
      if (model.termMonths != null) '${model.termMonths}',
      model.billingCycle.trim(),
    ].join();

    return _PackageDetailViewData(
      id: widget.packageId,
      title: model.nameFor(locale),
      pricePoints: model.price.toInt(),
      priceLabel: '${model.price}',
      totalData: model.dataLimit.trim(),
      speed: model.speed.trim(),
      periodLabel: cycle,
      popular: model.recommended,
      features: model.features,
      lineLabel: model.lineFor(locale),
      accent: PackageColor.resolve(hex: model.displayColor),
    );
  }

  void _closeProcessingDialog() {
    if (!_processingOpen) return;
    _processingOpen = false;
    if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<void> _buyNow() async {
    if (_submitting) return;

    final serviceType =
        PackageCatalog.tryParse(widget.catalog)?.installationServiceType;
    if (serviceType != null) {
      await openInstallationForProduct(
        context: context,
        ref: ref,
        serviceType: serviceType,
        productId: widget.packageId,
      );
      return;
    }

    final info = _resolveViewData(
      ref.read(packageListControllerProvider),
    );
    if (info == null) return;
    final productId = widget.packageId.trim();
    if (productId.isEmpty) {
      await showAppFailureModal(
        context,
        title: 'package.result_failure_title'.tr(),
        body: 'package.result_failure_body'.tr(),
      );
      return;
    }

    final confirmed = await showPackageBuyConfirmDrawer(
      context,
      packageTitle: info.title,
      pricePoints: info.pricePoints,
      totalData: info.totalData,
      periodLabel: info.periodLabel,
    );
    if (!mounted || !confirmed) return;

    String? password;
    while (mounted) {
      if (password == null) {
        if (!mounted) return;
        final entered = await showAppPasswordModal(
          context,
          title: 'package.password_title'.tr(),
          body: 'package.password_body'.tr(),
          amountPoints: info.pricePoints,
        );
        if (!mounted || entered == null || entered.isEmpty) return;
        password = entered;
      }

      Object? buyError;
      var wrongPassword = false;
      var offline = false;
      var serverDown = false;
      PackageBuyApiResult? response;
      setState(() => _submitting = true);
      final buyKey = _buyKey ??= IdempotencyKey.generate();
      try {
        await _showProcessing();
        try {
          response = await ref.read(packageBuyRepositoryProvider).buyPackage(
                productId: productId,
                password: password,
                idempotencyKey: buyKey,
              );
        } on ApiException catch (error) {
          if (isUnreachableError(error)) {
            offline = true;
          } else if (isServerUnavailableError(error)) {
            serverDown = true;
          } else if (isPayPasswordError(error)) {
            wrongPassword = true;
          } else {
            buyError = error;
          }
        } catch (error) {
          buyError = error;
        }
      } finally {
        _closeProcessingDialog();
        if (mounted) setState(() => _submitting = false);
      }
      if (!mounted) return;

      if (offline) {
        final retry = await showOfflineModal(context);
        if (!mounted || !retry) return;
        continue;
      }
      if (serverDown) {
        final retry = await showServerUnavailableModal(context);
        if (!mounted || !retry) return;
        continue;
      }

      final bought = response;
      if (bought != null) {
        final review = PackageBuyResult.isReviewStatus(bought.status) ||
            bought.message == MessageCodes.pkgManualReview;
        final processing = PackageBuyResult.isProcessingStatus(bought.status) ||
            bought.message == MessageCodes.pkgProcessing;
        if (bought.isSuccess || processing || review) {
          unawaited(
              ref.read(profileControllerProvider.notifier).fetchProfile());
          ref.invalidate(userProfileProvider);
          ref.invalidate(cachedUserProfileProvider);
          final totalData = (bought.totalData ?? '').trim().isNotEmpty
              ? bought.totalData
              : info.totalData;
          final extra = review
              ? PackageBuyResult.review(
                  packageId: info.id,
                  packageTitle: info.title,
                  pricePoints: info.pricePoints,
                  duration: info.periodLabel,
                  totalData: totalData,
                  autoRenew: false,
                  transactionId: bought.transactionNo ?? 'PKG-UNKNOWN',
                  orderNo: bought.orderNo ?? '',
                )
              : processing
                  ? PackageBuyResult.processing(
                      packageId: info.id,
                      packageTitle: info.title,
                      pricePoints: info.pricePoints,
                      duration: info.periodLabel,
                      totalData: totalData,
                      autoRenew: false,
                      transactionId: bought.transactionNo ?? 'PKG-UNKNOWN',
                      orderNo: bought.orderNo ?? '',
                    )
                  : PackageBuyResult.success(
                      packageId: info.id,
                      packageTitle: info.title,
                      pricePoints: info.pricePoints,
                      duration: info.periodLabel,
                      totalData: totalData,
                      autoRenew: false,
                      transactionId: bought.transactionNo ?? 'PKG-UNKNOWN',
                      orderNo: bought.orderNo ?? '',
                    );
          context.pushReplacementNamed(
            review
                ? RouteNames.packageBuyReview
                : processing
                    ? RouteNames.packageBuyProcessing
                    : RouteNames.packageBuySuccess,
            extra: extra,
          );
          return;
        }
        await showAppFailureModal(
          context,
          title: 'package.result_failure_title'.tr(),
          body: _packageBuyFailureBody(bought.message),
        );
        return;
      }
      if (wrongPassword) {
        password = null;
        final retry = await showAppRetryFailureModal(
          context,
          title: 'common.incorrect_password'.tr(),
          body: 'msg.user_002_body'.tr(),
        );
        if (!mounted || !retry) return;
        continue;
      }
      final error = buyError;
      if (error == null) return;
      await showAppFailureModal(
        context,
        title: isInsufficientWalletError(error)
            ? 'common.insufficient_balance'.tr()
            : 'package.result_failure_title'.tr(),
        body: isInsufficientWalletError(error)
            ? 'msg.ftth_003_body'.tr()
            : _packageBuyFailureBody(error),
      );
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.languageCode;
    final packageState = ref.watch(packageListControllerProvider);
    final info = _resolveViewData(packageState);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayPrimary,
      child: AppCurvedScaffold(
        key: ValueKey('package-detail-${widget.packageId}-$locale'),
        title: Text('package.title'.tr()),
        showBack: true,
        onBack: () => context.pop(),
        body: info == null
            ? _missingPackage(context, ref, packageState)
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  _PackageDetailCard(
                    name: info.lineLabel.trim().isNotEmpty
                        ? info.lineLabel.trim()
                        : info.title,
                    priceLabel: info.priceLabel,
                    periodLabel: info.periodLabel,
                    dataLabel: info.totalData,
                    speedLabel: info.speed,
                    accent: info.accent,
                  ),
                  const SizedBox(height: 18),
                  AppButton(
                    label: 'home.buy_now'.tr(),
                    onPressed: _submitting ? null : _buyNow,
                  ),
                ],
              ),
      ),
    );
  }

  PackageCatalogSnapshot _catalogSnapshot(PackageListState state) {
    final catalog = PackageCatalog.tryParse(widget.catalog);
    if (catalog != null) return state.of(catalog);
    if (state.isAnyLoading) return const PackageCatalogSnapshot();
    return state.of(PackageCatalog.cgNet);
  }

  Widget _missingPackage(
    BuildContext context,
    WidgetRef ref,
    PackageListState state,
  ) {
    final snapshot = _catalogSnapshot(state);
    if (snapshot.status == PackageListStatus.loading) {
      return const PackageDetailSkeleton();
    }
    if (snapshot.status == PackageListStatus.error) {
      if (isUnreachableMessage(snapshot.errorMessage)) {
        return OfflineEmptyState(
          onRetry: () =>
              ref.read(packageListControllerProvider.notifier).load(),
        );
      }
      if (isServerUnavailableMessage(snapshot.errorMessage)) {
        return ServerUnavailableEmptyState(
          recoveryKey: 'package-detail',
          onRetry: () =>
              ref.read(packageListControllerProvider.notifier).load(),
        );
      }
      return EmptyState(
        title: 'common.error'.tr(),
        message: apiMessageText(snapshot.errorMessage),
        actionLabel: 'common.retry'.tr(),
        onAction: () => ref.read(packageListControllerProvider.notifier).load(),
      );
    }
    return EmptyState(
      title: 'package.empty_title'.tr(),
      message: 'package.empty_body'.tr(),
    );
  }
}

String _packageBuyFailureBody(Object? error) {
  final code = error is ApiException
      ? error.code
      : error is String
          ? error
          : null;
  if (code == MessageCodes.pkgActivationRefunded) {
    return MessageCodes.locKeyBody(MessageCodes.pkgActivationRefunded).tr();
  }
  if (error is ApiException) return apiErrorText(error);
  return apiMessageText(
    error?.toString(),
    fallbackKey: 'package.result_failure_body',
  );
}

class _PackageDetailViewData {
  const _PackageDetailViewData({
    required this.id,
    required this.title,
    required this.pricePoints,
    required this.priceLabel,
    this.totalData = '',
    this.speed = '',
    required this.periodLabel,
    required this.popular,
    this.features = const [],
    this.lineLabel = '',
    required this.accent,
  });

  final String id;
  final String title;
  final int pricePoints;
  final String priceLabel;
  final String totalData;
  final String speed;
  final String periodLabel;
  final bool popular;
  final List<String> features;
  final String lineLabel;
  final Color accent;
}

class _PackageDetailCard extends StatelessWidget {
  const _PackageDetailCard({
    required this.name,
    required this.priceLabel,
    required this.periodLabel,
    required this.dataLabel,
    this.speedLabel = '',
    required this.accent,
  });

  final String name;
  final String priceLabel;
  final String periodLabel;
  final String dataLabel;
  final String speedLabel;
  final Color accent;

  static const _featureKeys = [
    'package.feature_unlimited',
    'package.feature_speed',
    'package.feature_router',
    'package.feature_term',
    'package.feature_anywhere',
  ];

  @override
  Widget build(BuildContext context) {
    final allowance = PackageAllowance.forProduct(
      totalData: dataLabel,
      speed: speedLabel,
    );
    final period = periodLabel.trim().isEmpty
        ? ''
        : (periodLabel.trim().startsWith('/')
            ? periodLabel.trim()
            : '/${periodLabel.trim()}');

    return Material(
      color: AppColors.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: 0,
            bottom: 0,
            width: 156,
            height: 92,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _DetailWavePainter(color: accent),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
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
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.english(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: accent,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          priceLabel,
                          maxLines: 1,
                          style: AppTheme.english(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: accent,
                            height: 1,
                          ),
                        ),
                        if (period.isNotEmpty)
                          Text(
                            period,
                            maxLines: 1,
                            style: AppTheme.english(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                              height: 1,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                if (allowance != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        allowance.value,
                        style: AppTheme.english(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: accent,
                          height: 1,
                        ),
                      ),
                      if (allowance.unit.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Text(
                          allowance.unit,
                          style: AppTheme.english(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accent,
                            height: 1,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  'package.detail_about'.tr(),
                  style: AppTheme.english(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1C1C1E),
                    height: 1.25,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'package.detail_description'.tr(),
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                    height: 1.5,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'package.features'.tr(),
                  style: AppTheme.english(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1C1C1E),
                    height: 1.25,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _featureKeys.length; i++) ...[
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
                          _featureKeys[i].tr(),
                          style: AppTheme.english(
                            fontSize: 14,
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
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailWavePainter extends CustomPainter {
  const _DetailWavePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..arcToPoint(
        Offset(size.width, size.height * 0.08),
        radius: Radius.elliptical(size.width * 1.05, size.height * 1.2),
        clockwise: false,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _DetailWavePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
