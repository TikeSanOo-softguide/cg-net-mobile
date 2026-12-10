import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../components/app_dialog/app_dialog.dart';
import '../../../../components/app_logo/app_logo.dart';
import '../../../../core/network/api_error_text.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/offline_navigation.dart';
import '../../../../core/router/route_names/route_names.dart';
import '../../../../core/theme/app_colors/app_colors.dart';
import '../../../../core/theme/app_style/app_style.dart';
import '../../../../core/theme/app_theme/app_theme.dart';
import '../../../../core/widgets/shimmer/shimmer.dart';
import '../../../../data/profile/profile_repository.dart';
import '../../../../models/user_model/user_model.dart';
import '../../../profile/profile/profile_controller.dart';
import '../bound_broadband.dart';
import '../bound_broadband_provider.dart';

UserProfileModel? _loadedProfile(WidgetRef ref) {
  final live = ref.read(profileControllerProvider);
  if (live.fullName.isNotEmpty ||
      live.phone.isNotEmpty ||
      live.accountNumber.isNotEmpty ||
      (live.username?.trim().isNotEmpty ?? false)) {
    return live;
  }
  return ref.read(cachedUserProfileProvider).valueOrNull;
}

bool _rememberBound(WidgetRef ref, UserProfileModel profile) {
  final accountNumber = profile.accountNumber.trim();
  final serviceType = profile.serviceType?.trim();
  if (accountNumber.isEmpty || serviceType == null || serviceType.isEmpty) {
    return false;
  }

  ref.read(boundBroadbandProvider.notifier).state = BoundBroadband(
    account: accountNumber,
    serviceType: serviceType,
  );
  return true;
}

Future<bool?> ensureBoundBroadband(
  BuildContext context,
  WidgetRef ref,
) async {
  if (ref.read(boundBroadbandProvider) != null) return true;

  final loaded = _loadedProfile(ref);
  if (loaded != null) return _rememberBound(ref, loaded);

  while (true) {
    try {
      final profile = await ref.read(userProfileProvider.future);
      if (!context.mounted) return null;
      return _rememberBound(ref, profile);
    } on ApiException catch (error) {
      if (!context.mounted) return null;
      if (isUnreachableError(error)) {
        final retry = await showOfflineModal(context);
        if (!context.mounted || !retry) return null;
        ref.invalidate(userProfileProvider);
        continue;
      }
      if (isServerUnavailableError(error)) {
        final retry = await showServerUnavailableModal(context);
        if (!context.mounted || !retry) return null;
        ref.invalidate(userProfileProvider);
        continue;
      }
      await showAppAlertModal(context, message: apiErrorText(error));
      return null;
    } on FormatException catch (error) {
      if (!context.mounted) return null;
      await showAppAlertModal(context, message: error.message);
      return null;
    }
  }
}

Future<void> onHomeBindTap(BuildContext context, WidgetRef ref) async {
  if (ref.read(boundBroadbandProvider) == null) {
    final isBound = await ensureBoundBroadband(context, ref);
    if (!context.mounted || isBound == null) return;
  }

  if (!context.mounted) return;
  await context.pushNamed(RouteNames.bindBroadband);
}

/// Fixed home top: glass logo, username + phone, broadband account — does not scroll.
class HomePinnedBar extends StatelessWidget {
  const HomePinnedBar({
    super.key,
    required this.username,
    required this.phone,
    required this.broadbandAccount,
    this.usernameLoading = false,
    this.accountLoading = false,
  });

  final String username;
  final String phone;
  final String broadbandAccount;
  final bool usernameLoading;
  final bool accountLoading;

  static const double _padTop = 14;
  static const double _padBottom = 8;

  /// Logo glass chip.
  static const double _chipSize = 40;

  /// Row tall enough for username text.
  static const double _rowH = 44;

  /// Status inset + vertical padding + content row.
  static double heightOf(BuildContext context) {
    return MediaQuery.paddingOf(context).top + _padTop + _rowH + _padBottom;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayPrimary,
      child: ColoredBox(
        color: AppColors.primary,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppStyle.pageMarginH,
              HomePinnedBar._padTop,
              AppStyle.pageMarginH,
              HomePinnedBar._padBottom,
            ),
            child: SizedBox(
              height: HomePinnedBar._rowH,
              child: Row(
                children: [
                  const _LiquidGlassChip(
                    child: AppLogo(
                      width: 32,
                      height: 26,
                      padding: 0,
                      borderRadius: 0,
                      backgroundColor: Colors.transparent,
                      showShadow: false,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        usernameLoading
                            ? const _OnPrimaryShimmer(width: 96, height: 11)
                            : Text(
                                username.isNotEmpty ? username : '—',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.english(
                                  color: AppColors.onPrimary.withValues(
                                    alpha: 0.82,
                                  ),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                        const SizedBox(height: 2),
                        accountLoading
                            ? const _OnPrimaryShimmer(width: 128, height: 14)
                            : Text(
                                phone.isNotEmpty ? phone : '—',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.english(
                                  color: AppColors.onPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                      ],
                    ),
                  ),
                  if (broadbandAccount.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => context.pushNamed(
                              RouteNames.bindBroadband,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            overlayColor: WidgetStateProperty.all(
                              Colors.white.withValues(alpha: 0.10),
                            ),
                            child: Ink(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  width: 0.7,
                                ),
                              ),
                              child: Text(
                                broadbandAccount,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                softWrap: false,
                                style: AppTheme.english(
                                  color: AppColors.onPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.15,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft chip — same wash as Balance label chip (clear glass fill + light rim).
class _LiquidGlassChip extends StatelessWidget {
  const _LiquidGlassChip({
    required this.child,
    this.size = HomePinnedBar._chipSize,
  });

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 0.7,
        ),
      ),
      child: child,
    );
  }
}

/// Scrollable header: balance (below the pinned bar).
class HomeBalanceHeader extends StatelessWidget {
  const HomeBalanceHeader({
    super.key,
    required this.balanceAmount,
    this.balanceLoading = false,
    required this.balanceVisible,
    required this.onToggleBalance,
  });

  final String balanceAmount;
  final bool balanceLoading;
  final bool balanceVisible;
  final VoidCallback onToggleBalance;

  /// Blue block height (content is centered inside).
  static const double sectionHeight = 162;

  /// Matches HomeQuickActions.hangBelow — room above the overlapping card.
  static const double cardClearance = 30;

  static const int _maskCount = 6;

  String get _visibleAmount {
    final raw = balanceAmount.replaceAll(',', '');
    final value = double.tryParse(raw);
    if (value == null) return balanceAmount;
    return NumberFormat('#,##0.00', 'en').format(value);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HomeBalanceHeader.sectionHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(AppStyle.radiusCurve),
              ),
              clipBehavior: Clip.hardEdge,
              child: ColoredBox(color: AppColors.primary),
            ),
          ),
          // Balance + amount — a little more top inset.
          Positioned(
            left: AppStyle.pageMarginH,
            right: AppStyle.pageMarginH,
            top: 30,
            bottom: HomeBalanceHeader.cardClearance,
            child: Center(child: _balanceBlock()),
          ),
        ],
      ),
    );
  }

  Widget _balanceBlock() {
    if (balanceVisible) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _balanceChip(),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              height: 40,
              child: Center(child: _amountSlot()),
            ),
          ),
        ],
      );
    }

    // Column width = Balance chip; stars share that width evenly.
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _balanceChip(),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              height: 40,
              child: balanceLoading
                  ? const Center(
                      child: _OnPrimaryShimmer(width: 108, height: 22),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < _maskCount; i++)
                          Text(
                            '*',
                            style: AppTheme.english(
                              color: AppColors.onPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              height: AppTheme.lineHeightMyanmarSafe,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _balanceChip() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggleBalance,
        borderRadius: BorderRadius.circular(12),
        overlayColor: WidgetStateProperty.all(
          Colors.white.withValues(alpha: 0.08),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 0.7,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                LucideIcons.wallet,
                color: AppColors.onPrimary,
                size: 11,
              ),
              const SizedBox(width: 4),
              Text(
                'home.balance_label'.tr(),
                style: AppTheme.english(
                  color: AppColors.onPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: AppTheme.lineHeightMyanmarSafe,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                balanceVisible ? LucideIcons.eye : LucideIcons.eye_off,
                color: AppColors.onPrimary,
                size: 11,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _amountSlot() {
    if (balanceLoading) {
      return const _OnPrimaryShimmer(width: 108, height: 22);
    }
    return _amountRow();
  }

  Widget _amountRow() {
    final amount = _visibleAmount;
    final dot = amount.lastIndexOf('.');
    final whole = dot >= 0 ? amount.substring(0, dot) : amount;
    final cents = dot >= 0 ? amount.substring(dot) : '';

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          whole,
          textAlign: TextAlign.center,
          style: AppTheme.english(
            color: AppColors.onPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
            height: AppTheme.lineHeightMyanmarSafe,
          ),
        ),
        if (cents.isNotEmpty)
          Text(
            cents,
            style: AppTheme.english(
              color: AppColors.onPrimary.withValues(alpha: 0.88),
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: AppTheme.lineHeightMyanmarSafe,
            ),
          ),
        const SizedBox(width: 5),
        Text(
          'Pts',
          style: AppTheme.english(
            color: AppColors.onPrimary.withValues(alpha: 0.92),
            fontSize: 17,
            fontWeight: FontWeight.w600,
            height: AppTheme.lineHeightMyanmarSafe,
          ),
        ),
      ],
    );
  }
}

/// Glass placeholder on the blue home header.
class _OnPrimaryShimmer extends StatelessWidget {
  const _OnPrimaryShimmer({required this.width, required this.height});

  final double width;
  final double height;

  static const _base = Color(0x38FFFFFF);
  static const _highlight = Color(0x73FFFFFF);

  @override
  Widget build(BuildContext context) {
    return ShimmerBox(
      width: width,
      height: height,
      borderRadius: 6,
      baseColor: _base,
      highlightColor: _highlight,
    );
  }
}
