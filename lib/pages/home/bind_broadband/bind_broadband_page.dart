import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../components/app_refresh_indicator/app_refresh_indicator.dart';
import '../../../components/app_button/app_button.dart';
import '../../../components/quick_action_icon_chip/quick_action_icon_chip.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/date_time_format.dart';
import '../../../core/widgets/shimmer/shimmer.dart';
import '../../../data/broadband/broadband_repository.dart';
import '../../../data/profile/profile_repository.dart';
import '../../../models/user_model/user_model.dart';
import 'bind_broadband_confirm_drawer.dart';
import '../../profile/profile/profile_controller.dart';
import '../home/bound_broadband.dart';
import '../home/bound_broadband_provider.dart';

class BindBroadbandPage extends ConsumerStatefulWidget {
  const BindBroadbandPage({super.key});

  @override
  ConsumerState<BindBroadbandPage> createState() => _BindBroadbandPageState();
}

class _BindBroadbandPageState extends ConsumerState<BindBroadbandPage> {
  final _account = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _serviceType = 'FTTH';
  bool _isSubmitting = false;
  bool _isBinding = false;
  bool _loadingBoundDetails = true;
  bool _boundDetailsUnavailable = false;
  bool _boundDetailsServerUnavailable = false;
  bool _boundDetailsOffline = false;
  bool get _isFormValid => _validateAccount(_account.text) == null;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAccountDetails);
  }

  Future<void> _loadAccountDetails() async {
    final bound = ref.read(boundBroadbandProvider);
    if (!mounted) return;

    if (bound == null) {
      setState(() {
        _loadingBoundDetails = false;
        _boundDetailsUnavailable = false;
        _boundDetailsServerUnavailable = false;
        _boundDetailsOffline = false;
      });
      return;
    }

    setState(() {
      _loadingBoundDetails = true;
      _boundDetailsUnavailable = false;
      _boundDetailsServerUnavailable = false;
      _boundDetailsOffline = false;
    });

    try {
      final user = await ref.read(profileRepositoryProvider).fetchProfile();
      if (!mounted) return;

      await ref.read(profileControllerProvider.notifier).updateProfile(user);
      _syncBoundFromProfile(user);
      ref.invalidate(cachedUserProfileProvider);

      // Fresh profile only — never keep showing a cached detail card.
      setState(() {
        _loadingBoundDetails = false;
        _boundDetailsUnavailable = false;
        _boundDetailsServerUnavailable = false;
        _boundDetailsOffline = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingBoundDetails = false;
        _boundDetailsUnavailable = true;
        _boundDetailsServerUnavailable = isServerUnavailableError(error);
        _boundDetailsOffline = isUnreachableError(error);
      });
    }
  }

  void _syncBoundFromProfile(UserProfileModel profile) {
    final account = profile.accountNumber.trim();
    final serviceType = profile.serviceType?.trim();
    if (account.isEmpty || serviceType == null || serviceType.isEmpty) {
      ref.read(boundBroadbandProvider.notifier).state = null;
      return;
    }
    ref.read(boundBroadbandProvider.notifier).state = BoundBroadband(
      account: account,
      serviceType: serviceType,
    );
  }

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

  void _updateServiceType(String value) {
    setState(() {
      _serviceType = value;
    });
  }

  String? _validateAccount(String? value) {
    final account = value?.trim() ?? '';

    if (account.isEmpty) {
      return 'broadband.validation.account_required'.tr();
    }

    if (account.length > 32) {
      return 'broadband.validation.account_max_length'.tr();
    }

    return null;
  }

  String _broadbandMessage(ApiException error) {
    final key = error.detail?.trim();
    if (key != null && key.isNotEmpty) {
      final loc = 'broadband.validation.$key';
      final translated = loc.tr();
      if (translated != loc) return translated;
    }
    return apiErrorText(error);
  }

  Future<void> _submit() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final bound = BoundBroadband(
      serviceType: _serviceType,
      account: _account.text.trim(),
    );

    setState(() {
      _isSubmitting = true;
      _isBinding = true;
    });

    try {
      Map<String, dynamic> response;
      while (true) {
        try {
          response = await LoadingHelper.runWithLoading(
            () => ref.read(broadbandRepositoryProvider).checkAccount(
                  accountNumber: bound.account,
                  serviceType: bound.serviceType,
                ),
          );
          break;
        } on ApiException catch (error) {
          if (!mounted) return;

          if (isUnreachableError(error)) {
            final shouldRetry = await showOfflineModal(context);
            if (!mounted || !shouldRetry) return;
            continue;
          }
          if (isServerUnavailableError(error)) {
            final shouldRetry = await showServerUnavailableModal(context);
            if (!mounted || !shouldRetry) return;
            continue;
          }

          await showAppFailureModal(
            context,
            title: 'broadband.validation.fail_title'.tr(),
            body: _broadbandMessage(error),
          );
          return;
        } catch (error, stackTrace) {
          debugPrint('Broadband account check failed: $error');
          debugPrintStack(stackTrace: stackTrace);

          if (!mounted) return;

          await showAppFailureModal(
            context,
            title: 'broadband.validation.fail_title'.tr(),
            body: 'broadband.validation.bind_fail_body'.tr(),
          );
          return;
        }
      }

      if (!mounted) return;

      Map<String, dynamic> accountDetails;
      try {
        accountDetails = _unwrapAccountDetails(response);
      } on FormatException catch (error, stackTrace) {
        debugPrint('Invalid broadband account check response: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (!mounted) return;
        await showAppFailureModal(
          context,
          title: 'broadband.validation.fail_title'.tr(),
          body: 'broadband.validation.bind_fail_body'.tr(),
        );
        return;
      }

      if (!mounted) return;
      final shouldBind = await showBindBroadbandConfirmDrawer(
        context,
        title: 'broadband.details_title'.tr(),
        details: [
          MapEntry(
            'home.service_type'.tr(),
            bound.serviceType == 'CG'
                ? 'installationApplication.cg_router'.tr()
                : bound.serviceType,
          ),
          MapEntry(
            'broadband.detail_account'.tr(),
            _accountDetail(
              accountDetails,
              ['account_number', 'account'],
              fallback: bound.account,
            ),
          ),
          MapEntry(
            'broadband.detail_name'.tr(),
            _accountDetail(accountDetails, ['account_name', 'name']),
          ),
          MapEntry(
            'broadband.detail_mobile'.tr(),
            _accountDetail(accountDetails, ['phone', 'mobile']),
          ),
          MapEntry(
            'broadband.detail_address'.tr(),
            _accountDetail(accountDetails, ['address']),
          ),
          MapEntry(
            'installationApplication.network_provider'.tr(),
            _localizedProductLine(accountDetails, context.locale.languageCode),
          ),
        ],
        cancelLabel: 'common.cancel'.tr(),
        confirmLabel: 'broadband.bind_now'.tr(),
      );

      if (!mounted || !shouldBind) return;

      while (true) {
        try {
          await LoadingHelper.runWithLoading(
            () => ref.read(broadbandRepositoryProvider).connect(
                  accountNumber: bound.account,
                  serviceType: bound.serviceType,
                ),
          );
          break;
        } on ApiException catch (error) {
          if (!mounted) return;

          if (isUnreachableError(error)) {
            final shouldRetry = await showOfflineModal(context);
            if (!mounted || !shouldRetry) return;
            continue;
          }
          if (isServerUnavailableError(error)) {
            final shouldRetry = await showServerUnavailableModal(context);
            if (!mounted || !shouldRetry) return;
            continue;
          }

          await showAppFailureModal(
            context,
            title: 'broadband.validation.fail_title'.tr(),
            body: _broadbandMessage(error),
          );
          return;
        } catch (error, stackTrace) {
          debugPrint('Broadband bind failed: $error');
          debugPrintStack(stackTrace: stackTrace);

          if (!mounted) return;

          await showAppFailureModal(
            context,
            title: 'broadband.validation.fail_title'.tr(),
            body: 'broadband.validation.bind_fail_body'.tr(),
          );
          return;
        }
      }

      if (!mounted) return;

      ref.read(boundBroadbandProvider.notifier).state = bound;
      ref.invalidate(userProfileProvider);
      final profileRefresh =
          ref.read(profileControllerProvider.notifier).fetchProfile();

      await showAppSuccessModal(
        context,
        title: 'home.bind_success_title'.tr(),
        body: 'home.bind_success_body'.tr(),
      );

      try {
        await profileRefresh;
      } catch (error, stackTrace) {
        debugPrint('Profile refresh after broadband binding failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      final profileController = ref.read(profileControllerProvider.notifier);
      final refreshedProfile = ref.read(profileControllerProvider);
      await profileController.updateProfile(
        refreshedProfile.copyWith(
          productName: _accountDetail(
            accountDetails,
            ['productName'],
            fallback: refreshedProfile.productName,
          ),
          productNameEn: _accountDetail(
            accountDetails,
            ['productNameEn'],
            fallback: refreshedProfile.productNameEn,
          ),
          productNameMy: _accountDetail(
            accountDetails,
            ['productNameMy'],
            fallback: refreshedProfile.productNameMy,
          ),
          productNameZh: _accountDetail(
            accountDetails,
            ['productNameZh'],
            fallback: refreshedProfile.productNameZh,
          ),
          productLine: _accountDetail(
            accountDetails,
            ['productLine'],
            fallback: refreshedProfile.productLine,
          ),
          productLineEn: _accountDetail(
            accountDetails,
            ['productLineEn'],
            fallback: refreshedProfile.productLineEn,
          ),
          productLineMy: _accountDetail(
            accountDetails,
            ['productLineMy'],
            fallback: refreshedProfile.productLineMy,
          ),
          productLineZh: _accountDetail(
            accountDetails,
            ['productLineZh'],
            fallback: refreshedProfile.productLineZh,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isBinding = false;
        });
      }
    }
  }

  Map<String, dynamic> _unwrapAccountDetails(Map<String, dynamic> response) {
    var details = response;
    for (var depth = 0; depth < 3; depth++) {
      final nested = details['data'];
      if (nested is! Map) break;
      details = Map<String, dynamic>.from(nested);
    }

    const accountFields = {
      'account_number',
      'account',
      'account_name',
      'name',
      'phone',
      'mobile',
      'address',
    };
    if (!details.keys.any(accountFields.contains)) {
      throw const FormatException('Account check response has no account data');
    }
    return details;
  }

  String _accountDetail(
    Map<String, dynamic> details,
    List<String> keys, {
    String? fallback,
  }) {
    for (final key in keys) {
      final value = details[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return fallback ?? '—';
  }

  String _localizedProductLine(Map<String, dynamic> details, String locale) {
    final localizedKey = switch (locale.trim().toLowerCase()) {
      'my' => 'productLineMy',
      'zh' => 'productLineZh',
      _ => 'productLineEn',
    };
    return _accountDetail(details, [localizedKey, 'productLine']);
  }

  Future<void> _onRemove(BoundBroadband bound) async {
    if (_isSubmitting) return;

    final confirmed = await showAppConfirmModal(
      context,
      title: 'common.remove_ask'.tr(),
      body: 'home.remove_broadband_confirm_body'.tr(),
    );

    if (!mounted || !confirmed) return;

    setState(() => _isSubmitting = true);

    try {
      while (true) {
        try {
          await LoadingHelper.runWithLoading(
            () => ref.read(broadbandRepositoryProvider).unbindAccount(
                  serviceType: bound.serviceType,
                  accountNumber: bound.account,
                ),
          );

          if (!mounted) return;

          ref.read(boundBroadbandProvider.notifier).state = null;
          ref.invalidate(userProfileProvider);
          ref.invalidate(cachedUserProfileProvider);

          setState(() {
            _account.clear();
            _serviceType = 'FTTH';
            _formKey.currentState?.reset();
          });

          try {
            await ref.read(profileControllerProvider.notifier).fetchProfile();
          } catch (error, stackTrace) {
            debugPrint('Profile refresh after unbinding failed: $error');
            debugPrintStack(stackTrace: stackTrace);
          }

          return;
        } on ApiException catch (error) {
          if (!mounted) return;

          if (isUnreachableError(error)) {
            final shouldRetry = await showOfflineModal(context);
            if (!mounted || !shouldRetry) return;
            continue;
          }
          if (isServerUnavailableError(error)) {
            final shouldRetry = await showServerUnavailableModal(context);
            if (!mounted || !shouldRetry) return;
            continue;
          }

          await showAppFailureModal(
            context,
            title: 'broadband.validation.fail_title'.tr(),
            body: _broadbandMessage(error),
          );
          return;
        } catch (_) {
          if (!mounted) return;

          await showAppFailureModal(
            context,
            title: 'broadband.validation.fail_title'.tr(),
            body: 'broadband.validation.unbind_fail_body'.tr(),
          );
          return;
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bound = ref.watch(boundBroadbandProvider);
    final displayedBound = _isSubmitting && _isBinding ? null : bound;
    final profile = ref.watch(profileControllerProvider);

    return AppCurvedScaffold(
      title: Text(
        displayedBound == null
            ? context.tr('broadband.bind_now')
            : context.tr('home.broadband_account'),
      ),
      showBack: true,
      body: displayedBound != null &&
              !_loadingBoundDetails &&
              _boundDetailsUnavailable
          ? AppRefreshIndicator(
              onRefresh: _loadAccountDetails,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: SizedBox(
                    height: constraints.maxHeight,
                    child: Center(
                      child: _boundDetailsOffline
                          ? OfflineEmptyState(
                              scrollable: false,
                              onRetry: _loadAccountDetails,
                            )
                          : _boundDetailsServerUnavailable
                              ? ServerUnavailableEmptyState(
                                  scrollable: false,
                                  recoveryKey: 'bind-broadband-details',
                                  onRetry: _loadAccountDetails,
                                )
                              : _BoundAccountLoadError(
                                  onRetry: () => _loadAccountDetails(),
                                ),
                    ),
                  ),
                ),
              ),
            )
          : AppRefreshIndicator(
              onRefresh: _loadAccountDetails,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (displayedBound == null)
                    _BindForm(
                      formKey: _formKey,
                      account: _account,
                      serviceType: _serviceType,
                      isSubmitting: _isSubmitting,
                      isFormValid: _isFormValid,
                      onAccountChanged: (_) => setState(() {}),
                      onServiceTypeChanged: _updateServiceType,
                      validateAccount: _validateAccount,
                      onSubmit: _submit,
                    )
                  else if (_loadingBoundDetails)
                    const _BoundAccountSkeleton()
                  else
                    _BoundAccountCard(
                      bound: displayedBound,
                      profile: profile,
                      isSubmitting: _isSubmitting,
                      onRemove: () => _onRemove(displayedBound),
                    ),
                ],
              ),
            ),
    );
  }
}

class _BoundAccountSkeleton extends StatelessWidget {
  const _BoundAccountSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: AppCard(
        elevated: false,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        borderRadius: AppStyle.borderRadiusListCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.center,
              child: ShimmerBox(width: 36, height: 36, borderRadius: 12),
            ),
            const SizedBox(height: 8),
            const Center(child: ShimmerBox(width: 150, height: 16)),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: AppStyle.borderRadiusListCard,
              ),
              child: const Column(
                children: [
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                  SizedBox(height: 14),
                  _BoundDetailSkeletonRow(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoundDetailSkeletonRow extends StatelessWidget {
  const _BoundDetailSkeletonRow();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        ShimmerBox(width: 82, height: 12),
        Spacer(),
        ShimmerBox(width: 104, height: 12),
      ],
    );
  }
}

class _BoundAccountLoadError extends StatelessWidget {
  const _BoundAccountLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: false,
      padding: const EdgeInsets.all(16),
      borderRadius: AppStyle.borderRadiusListCard,
      child: Column(
        children: [
          Text(
            'common.error'.tr(),
            textAlign: TextAlign.center,
            style: AppTheme.body(color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text('common.retry'.tr()),
          ),
        ],
      ),
    );
  }
}

class _BindForm extends StatelessWidget {
  const _BindForm({
    required this.formKey,
    required this.account,
    required this.serviceType,
    required this.isSubmitting,
    required this.isFormValid,
    required this.onAccountChanged,
    required this.onServiceTypeChanged,
    required this.validateAccount,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController account;
  final String serviceType;
  final bool isSubmitting;
  final bool isFormValid;
  final ValueChanged<String> onAccountChanged;
  final ValueChanged<String> onServiceTypeChanged;
  final String? Function(String?) validateAccount;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        borderRadius: AppStyle.borderRadiusListCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _ConnectLead(),
            const SizedBox(height: 12),
            AppInput(
              controller: account,
              label: '${'home.broadband_account'.tr()} *',
              hint: 'home.broadband_account_hint'.tr(),
              prefixIcon: LucideIcons.router,
              textInputAction: TextInputAction.done,
              reserveErrorSpace: true,
              onChanged: onAccountChanged,
              onSubmitted: (_) {
                if (isFormValid && !isSubmitting) onSubmit();
              },
              validator: validateAccount,
            ),
            const SizedBox(height: 4),
            _ServiceTypeRadios(
              value: serviceType,
              onChanged: onServiceTypeChanged,
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'broadband.bind_now'.tr(),
              height: 44,
              fontSize: 14,
              onPressed: isFormValid && !isSubmitting ? onSubmit : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoundAccountCard extends StatelessWidget {
  const _BoundAccountCard({
    required this.bound,
    required this.profile,
    required this.isSubmitting,
    required this.onRemove,
  });

  final BoundBroadband bound;
  final UserProfileModel profile;
  final bool isSubmitting;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final productName = profile.productName.trim();
    final match = RegExp(r'_(\d*)个?月$').firstMatch(productName);
    final durationNumber = match?.group(1);
    final durationCount = int.tryParse(durationNumber ?? '') ?? 1;
    final duration = match == null
        ? ''
        : durationCount == 1
            ? 'installationApplication.period_1'.tr()
            : 'installationApplication.period_n'
                .tr(namedArgs: {'count': '$durationCount'});
    final productSpeed = profile.productSpeed.trim().isNotEmpty
        ? '${profile.productSpeed.trim().replaceAll(RegExp(r'M$', caseSensitive: false), '')} Mbps'
        : '';
    final parsedPrice = num.tryParse(profile.productPrice.trim());
    final productPriceLabel = parsedPrice == null
        ? (profile.productPrice.trim().isEmpty
            ? ''
            : '${profile.productPrice.trim()} Pts')
        : '${NumberFormat('#,##0.0', 'en').format(parsedPrice)} Pts';

    return AppCard(
      elevated: false,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      borderRadius: AppStyle.borderRadiusListCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.center,
            child: QuickActionIconChip(
              asset: QuickActionIconChip.bindAsset,
              background: QuickActionIconChip.bindSoft,
              tint: AppColors.success,
              size: 36,
              iconSize: 20,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('broadband.details_title'),
            textAlign: TextAlign.center,
            style: AppTheme.english(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
              height: 1.25,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: AppStyle.borderRadiusListCard,
            ),
            child: Column(
              children: [
                _DetailRow(
                  label: context.tr('home.service_type'),
                  value: bound.serviceType,
                ),
                _DetailRow(
                  label: context.tr('installationApplication.network_provider'),
                  value: profile.productLineFor(context.locale.languageCode),
                ),
                _DetailRow(
                  label: context.tr('broadband.detail_account'),
                  value: bound.account,
                ),
                if (profile.accountName.trim().isNotEmpty)
                  _DetailRow(
                    label: context.tr('broadband.detail_name'),
                    value: profile.accountName.trim(),
                  ),
                if (profile.accountPhone.trim().isNotEmpty)
                  _DetailRow(
                    label: context.tr('broadband.detail_mobile'),
                    value: profile.accountPhone,
                  ),
                _DetailRow(
                  label: context.tr('package.speed'),
                  value: productSpeed,
                ),
                _DetailRow(
                  label: context.tr('broadband.duration'),
                  value: duration.trim(),
                ),
                if (productPriceLabel.isNotEmpty)
                  _DetailRow(
                    label: context.tr('broadband.detail_price'),
                    value: productPriceLabel,
                  ),
                if (profile.endTime.trim().isNotEmpty)
                  _DetailRow(
                    label: context.tr('broadband.detail_end_time'),
                    value: formatReceiptDateTimeText(profile.endTime),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final natural = _actionWidth(context);
              final fitted = (constraints.maxWidth - gap) / 2;
              final width = natural < fitted ? natural : fitted;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: width,
                    height: 36,
                    child: OutlinedButton(
                      onPressed: () => context.pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.primary),
                        minimumSize: Size(width, 36),
                        maximumSize: Size(width, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppStyle.radiusButton),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'common.back'.tr(),
                          maxLines: 1,
                          style: AppTheme.english(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: gap),
                  SizedBox(
                    width: width,
                    child: AppButton(
                      label: context.tr('broadband.remove_account'),
                      height: 36,
                      fontSize: 12,
                      onPressed: isSubmitting ? null : onRemove,
                      backgroundColor: AppColors.error,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

double _actionWidth(BuildContext context) {
  final back = _labelWidth(
    context,
    'common.back'.tr(),
    AppTheme.english(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.primary,
    ),
  );
  final remove = _labelWidth(
    context,
    'broadband.remove_account'.tr(),
    AppTheme.button().copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.4,
      height: AppTheme.lineHeightMyanmarSafe,
    ),
  );
  final wider = back > remove ? back : remove;
  return wider + 32;
}

double _labelWidth(BuildContext context, String label, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    maxLines: 1,
  )..layout();
  return painter.width;
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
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
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectLead extends StatelessWidget {
  const _ConnectLead();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: const QuickActionIconChip(
            asset: QuickActionIconChip.bindAsset,
            background: QuickActionIconChip.bindSoft,
            tint: AppColors.success,
            iconSize: 20,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'broadband.connect_here'.tr(),
            style: AppTheme.english(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: AppStyle.lineHeightTitle,
              letterSpacing: -0.15,
            ),
          ),
        ),
      ],
    );
  }
}

class _ServiceTypeRadios extends StatelessWidget {
  const _ServiceTypeRadios({
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('home.service_type'),
          style: AppTheme.english(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
            height: AppTheme.lineHeightMyanmarSafe,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _ServiceRadioTile(
                label: 'FTTH',
                icon: LucideIcons.wifi,
                selected: value == 'FTTH',
                onTap: () => onChanged('FTTH'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ServiceRadioTile(
                label: 'CG Router',
                icon: LucideIcons.router,
                selected: value == 'CG',
                onTap: () => onChanged('CG'),
              ),
            ),
          ],
        ),
        if (value != 'FTTH' && value != 'CG') ...[
          const SizedBox(height: 8),
          _ServiceRadioTile(
            label: value,
            icon: LucideIcons.router,
            selected: true,
          ),
        ],
      ],
    );
  }
}

class _ServiceRadioTile extends StatelessWidget {
  const _ServiceRadioTile({
    required this.label,
    required this.icon,
    required this.selected,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.surface : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(
                  icon,
                  size: 13,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTheme.english(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                    height: AppTheme.lineHeightMyanmarSafe,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _RadioMark(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.textMuted,
          width: 1.5,
        ),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: selected ? 7 : 0,
        height: selected ? 7 : 0,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primary,
        ),
      ),
    );
  }
}
