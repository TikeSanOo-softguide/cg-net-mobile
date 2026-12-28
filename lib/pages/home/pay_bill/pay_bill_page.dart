import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/processing_status/processing_status.dart';
import '../../../components/app_card/app_card.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../components/app_dialog/app_dialog.dart';
import '../../../components/app_input/app_input.dart';
import '../../../core/network/api_error_text.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/message_codes.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/storage/local_prefs/local_prefs.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../data/pay_bill/pay_bill_repository.dart';
import '../../../data/profile/profile_repository.dart';
import '../../../data/requests/installation_application/installation_application_repository.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';
import '../../profile/profile/profile_controller.dart';
import '../../requests/installation_application/installation_plan_catalog.dart';
import 'pay_bill_result.dart';
import 'pay_bill_term_page.dart';
import 'pay_bill_ticket.dart';
import '../home/bound_broadband_provider.dart';

class PayBillPage extends ConsumerStatefulWidget {
  const PayBillPage({super.key});

  @override
  ConsumerState<PayBillPage> createState() => _PayBillPageState();
}

class _FavoriteAccount {
  const _FavoriteAccount({required this.account, required this.serviceType});

  final String account;
  final String serviceType;

  Map<String, String> toJson() => {
        'account': account,
        'service_type': serviceType,
      };

  static _FavoriteAccount? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final account = raw['account']?.toString().trim() ?? '';
    final serviceType = raw['service_type']?.toString().trim() ?? '';
    if (account.isEmpty || (serviceType != 'FTTH' && serviceType != 'CG')) {
      return null;
    }
    return _FavoriteAccount(account: account, serviceType: serviceType);
  }
}

enum _PayStep { account, term, confirm }

class _PayBillPageState extends ConsumerState<PayBillPage> {
  static const _favoritesKey = 'pay_bill_favorites_v1';

  final _account = TextEditingController();
  final _remark = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _mode = 'mine';
  String _serviceType = 'FTTH';
  bool _checking = false;
  bool _paying = false;
  var _processingOpen = false;
  bool _favorite = false;
  _PayStep _step = _PayStep.account;
  PayBillQuote? _quote;
  String? _payKey;
  List<_FavoriteAccount> _favorites = const [];
  List<InstallationApplicationOption> _packages = const [];
  bool _termLoading = false;
  bool _termFailed = false;
  Object? _termError;
  String? _remarkServerError;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadFavorites);
  }

  @override
  void dispose() {
    _account.dispose();
    _remark.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_favoritesKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final items = decoded
          .map(_FavoriteAccount.fromJson)
          .whereType<_FavoriteAccount>()
          .toList();
      if (!mounted) return;
      setState(() => _favorites = items);
    } catch (_) {}
  }

  Future<void> _saveFavorites(List<_FavoriteAccount> items) async {
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      _favoritesKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
    if (!mounted) return;
    setState(() => _favorites = items);
  }

  String? get _myAccount {
    final bound = ref.read(boundBroadbandProvider);
    if (bound != null && bound.account.trim().isNotEmpty) {
      return bound.account.trim();
    }
    final profile = ref.read(profileControllerProvider);
    final account = profile.accountNumber.trim();
    return account.isEmpty ? null : account;
  }

  String get _myServiceType {
    final bound = ref.read(boundBroadbandProvider);
    if (bound != null && bound.serviceType.trim().isNotEmpty) {
      return payBillServiceType(bound.serviceType);
    }
    final service = payBillServiceType(
      ref.read(profileControllerProvider).serviceType,
    );
    if (service == 'FTTH' || service == 'CG') return service;
    return 'FTTH';
  }

  bool get _linked => _myAccount != null;

  String get _payMode => _linked ? _mode : 'other';

  String? _selectedAccount() {
    if (_payMode == 'mine') return _myAccount;
    final account = _account.text.trim();
    return account.isEmpty ? null : account;
  }

  String _selectedService() =>
      _payMode == 'mine' ? _myServiceType : _serviceType;

  Future<void> _check() async {
    if (_checking) return;
    if (_payMode == 'other' && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final account = _selectedAccount();
    if (account == null) return;

    setState(() => _checking = true);
    try {
      while (true) {
        try {
          final quote = await LoadingHelper.runWithLoading(
            () => ref.read(payBillRepositoryProvider).check(
                  accountNumber: account,
                  serviceType: _selectedService(),
                ),
          );
          if (!mounted) return;
          final saved = _favorites.any(
            (item) =>
                item.account == quote.account &&
                item.serviceType == quote.serviceType,
          );
          setState(() {
            _quote = quote;
            _favorite = saved;
            _payKey = null;
            _packages = const [];
            _termFailed = false;
            _termError = null;
            _step = _PayStep.term;
          });
          await _loadTerms();
          return;
        } on ApiException catch (error) {
          if (!mounted) return;
          if (isUnreachableError(error)) {
            final retry = await showOfflineModal(context);
            if (!mounted || !retry) return;
            continue;
          }
          if (isServerUnavailableError(error)) {
            final retry = await showServerUnavailableModal(context);
            if (!mounted || !retry) return;
            continue;
          }
          final failure = _billCheckFailure(error);
          await showAppFailureModal(
            context,
            title: failure.$1,
            body: failure.$2,
          );
          return;
        }
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  (String, String) _billCheckFailure(ApiException error) {
    final code = error.code;
    if (code == MessageCodes.ftthAccountMissing ||
        code == MessageCodes.ftthBillingFailed) {
      return ('${MessageCodes.locKey(code!)}_title'.tr(), apiErrorText(error));
    }
    return ('common.error'.tr(), apiErrorText(error));
  }

  Future<void> _toggleFavorite(bool value) async {
    final quote = _quote;
    if (quote == null || _payMode != 'other') return;
    setState(() => _favorite = value);
    final next = _favorites
        .where((item) => !(item.account == quote.account &&
            item.serviceType == quote.serviceType))
        .toList();
    if (value) {
      next.insert(
        0,
        _FavoriteAccount(
            account: quote.account, serviceType: quote.serviceType),
      );
    }
    await _saveFavorites(next);
  }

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

  void _closeProcessingDialog() {
    if (!_processingOpen) return;
    _processingOpen = false;
    if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  bool _isRemarkLimitError(Object error) {
    if (error is! ApiException || error.failure != ApiFailure.validation) {
      return false;
    }
    final data = error.responseData;
    if (data is! Map) return false;
    final errors = data['errors'];
    return errors is Map && errors.containsKey('remark');
  }

  void _showRemarkLimitError() {
    setState(() {
      _remarkServerError = 'home.pay_bill_remark_max_length'.tr();
    });
  }

  Future<void> _pay() async {
    final quote = _quote;
    if (quote == null || _paying) return;
    if (_remark.text.runes.length > _RemarkCard.maxLength) {
      _showRemarkLimitError();
      return;
    }

    String? password;
    while (mounted) {
      if (password == null) {
        if (!mounted) return;
        final entered = await showAppPasswordModal(
          context,
          title: 'home.pay_bill_password_title'.tr(),
          body: 'home.pay_bill_password_body'.tr(),
          amountPoints: quote.outstandingAmount.round(),
        );
        if (!mounted || entered == null || entered.isEmpty) return;
        password = entered;
      }

      Object? payError;
      var wrongPassword = false;
      var offline = false;
      var serverDown = false;
      var remarkTooLong = false;
      PayBillReceipt? receipt;
      _paying = true;
      final key = _payKey ??= _newKey();
      try {
        await _showProcessing();
        try {
          receipt = await ref.read(payBillRepositoryProvider).pay(
                accountNumber: quote.account,
                serviceType: quote.serviceType,
                idempotencyKey: key,
                password: password,
                remark: _remark.text.trim(),
                productId: quote.productId,
              );
        } on ApiException catch (error) {
          if (isUnreachableError(error)) {
            offline = true;
          } else if (isServerUnavailableError(error)) {
            serverDown = true;
          } else if (isPayPasswordError(error)) {
            wrongPassword = true;
          } else if (_isRemarkLimitError(error)) {
            remarkTooLong = true;
          } else {
            payError = error;
          }
        }
      } finally {
        _closeProcessingDialog();
        _paying = false;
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
      if (remarkTooLong) {
        _showRemarkLimitError();
        return;
      }

      final paid = receipt;
      if (paid != null) {
        unawaited(
          ref.read(profileControllerProvider.notifier).fetchProfile(),
        );
        ref.invalidate(userProfileProvider);
        ref.invalidate(cachedUserProfileProvider);
        final note = paid.remark.trim().isNotEmpty
            ? paid.remark.trim()
            : _remark.text.trim();
        final locale = context.locale.languageCode;
        final paidProductLine = paid.productLineFor(locale);
        final quotedProductLine = _quote?.productLineFor(locale) ?? '';
        final result = PayBillResult.fromPayment(
          status: paid.status,
          amountPoints: paid.amountPoints,
          account: paid.account,
          serviceType: paid.serviceType,
          productLabel: paid.productLabel,
          speed: paid.productSpeed,
          transactionId: paid.transactionNo,
          orderNo: paid.orderNo,
          occurredAt: paid.createdAt,
          remark: note,
          accountName: paid.customerName,
          packageType: paidProductLine.isNotEmpty
              ? paidProductLine
              : quotedProductLine.isNotEmpty
                  ? quotedProductLine
                  : paid.productName,
          monthCycle:
              paid.monthCycle > 0 ? paid.monthCycle : (_quote?.monthCycle ?? 0),
          monthCycleUnit: paid.monthCycleUnit.trim().isNotEmpty
              ? paid.monthCycleUnit
              : (_quote?.monthCycleUnit ?? ''),
          endTime: paid.endTime.trim().isNotEmpty
              ? paid.endTime
              : (_quote?.endTime ?? ''),
        );
        context.pushReplacementNamed(
          result.namedRoute,
          extra: result,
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
      final error = payError;
      if (error == null) return;
      await showAppFailureModal(
        context,
        title: isInsufficientWalletError(error)
            ? 'common.insufficient_balance'.tr()
            : 'home.pay_bill_result_failure_title'.tr(),
        body: isInsufficientWalletError(error)
            ? 'msg.ftth_003_body'.tr()
            : _payBillFailureBody(error),
      );
      return;
    }
  }

  Future<void> _loadTerms() async {
    final quote = _quote;
    if (quote == null) return;
    setState(() {
      _termLoading = true;
      _termFailed = false;
      _termError = null;
    });
    try {
      final products = await ref
          .read(installationApplicationRepositoryProvider)
          .fetchProducts(quote.serviceType);
      if (!mounted) return;
      final matched = matchingPayBillProducts(
        products: products,
        productLine: quote.productLine,
        productSpeed: quote.productSpeed,
      );
      setState(() {
        _packages = matched;
        _termLoading = false;
        _quote = _quoteWithDefaultCycle(quote, matched);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _termLoading = false;
        _termFailed = true;
        _termError = error;
        _packages = const [];
      });
    }
  }

  PayBillQuote _quoteWithDefaultCycle(
    PayBillQuote quote,
    List<InstallationApplicationOption> packages,
  ) {
    if (packages.isEmpty) return quote;
    InstallationApplicationOption? selected;
    for (final product in packages) {
      if (product.productId == quote.productId) {
        selected = product;
        break;
      }
    }
    if (selected == null && quote.monthCycle > 0) {
      for (final product in packages) {
        if (product.monthCycle != quote.monthCycle) continue;
        if (quote.monthCycleUnit.isNotEmpty &&
            product.monthCycleUnit != quote.monthCycleUnit) {
          continue;
        }
        selected = product;
        break;
      }
    }
    selected ??= packages.first;
    return quote.applyProduct(selected);
  }

  void _selectCycle(int cycle) {
    final quote = _quote;
    if (quote == null) return;
    final speedMbps = payBillSpeedMbps(quote.productSpeed);
    final product = matchedProduct(
      products: _packages,
      productLine: quote.productLine.trim(),
      speedMbps: speedMbps > 0 ? speedMbps : null,
      monthCycle: cycle,
    );
    if (product == null) return;
    setState(() {
      _payKey = null;
      _quote = quote.applyProduct(product);
    });
  }

  String _newKey() {
    final now = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final salt = Random().nextInt(0x7fffffff).toRadixString(16);
    return 'bill-$now-$salt';
  }

  void _back() {
    if (_step == _PayStep.term) {
      setState(() => _step = _PayStep.account);
      return;
    }
    if (_step == _PayStep.confirm) {
      setState(() => _step = _PayStep.term);
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final bound = ref.watch(boundBroadbandProvider);
    final profile = ref.watch(profileControllerProvider);
    final myAccount = (bound?.account ?? profile.accountNumber).trim();

    return AppCurvedScaffold(
      title: Text('home.service_pay'.tr()),
      showBack: true,
      onBack: _back,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                if (_step == _PayStep.account)
                  _AccountSheet(
                    myAccount: myAccount,
                    mode: myAccount.isEmpty ? 'other' : _mode,
                    account: _account,
                    formKey: _formKey,
                    serviceType: _serviceType,
                    favorites: _favorites,
                    onMode: (value) => setState(() => _mode = value),
                    onServiceType: (value) =>
                        setState(() => _serviceType = value),
                    onPickFavorite: (item) {
                      _account.text = item.account;
                      setState(() => _serviceType = item.serviceType);
                    },
                    onRemoveFavorite: (item) {
                      _saveFavorites(
                        _favorites
                            .where(
                              (saved) =>
                                  saved.account != item.account ||
                                  saved.serviceType != item.serviceType,
                            )
                            .toList(),
                      );
                    },
                  )
                else if (_step == _PayStep.term && _quote != null)
                  PayBillTermSheet(
                    quote: _quote!,
                    packages: _packages,
                    loading: _termLoading,
                    failed: _termFailed,
                    error: _termError,
                    onRetry: _loadTerms,
                    onSelectCycle: _selectCycle,
                  )
                else if (_step == _PayStep.confirm && _quote != null) ...[
                  _ConfirmCard(
                    quote: _quote!,
                    showFavorite: _payMode == 'other',
                    favorite: _favorite,
                    onFavorite: _toggleFavorite,
                  ),
                  const SizedBox(height: 8),
                  const _PayConfirmWarning(),
                  const SizedBox(height: 8),
                  _RemarkCard(
                    controller: _remark,
                    serverError: _remarkServerError,
                    onChanged: () {
                      if (_remarkServerError == null) return;
                      setState(() => _remarkServerError = null);
                    },
                  ),
                ],
              ],
            ),
          ),
          Container(
            color: AppColors.background,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: AppButton(
                    label: switch (_step) {
                      _PayStep.account => 'home.pay_bill_check'.tr(),
                      _PayStep.term => 'common.continue'.tr(),
                      _PayStep.confirm => 'home.pay_bill_confirm'.tr(),
                    },
                    onPressed: (_checking ||
                            _paying ||
                            (_step == _PayStep.account &&
                                _payMode == 'mine' &&
                                myAccount.isEmpty) ||
                            (_step == _PayStep.term && _termLoading))
                        ? null
                        : () {
                            switch (_step) {
                              case _PayStep.account:
                                _check();
                              case _PayStep.term:
                                setState(() => _step = _PayStep.confirm);
                              case _PayStep.confirm:
                                _pay();
                            }
                          },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountSheet extends StatelessWidget {
  const _AccountSheet({
    required this.myAccount,
    required this.mode,
    required this.account,
    required this.formKey,
    required this.serviceType,
    required this.favorites,
    required this.onMode,
    required this.onServiceType,
    required this.onPickFavorite,
    required this.onRemoveFavorite,
  });

  final String myAccount;
  final String mode;
  final TextEditingController account;
  final GlobalKey<FormState> formKey;
  final String serviceType;
  final List<_FavoriteAccount> favorites;
  final ValueChanged<String> onMode;
  final ValueChanged<String> onServiceType;
  final ValueChanged<_FavoriteAccount> onPickFavorite;
  final ValueChanged<_FavoriteAccount> onRemoveFavorite;

  @override
  Widget build(BuildContext context) {
    final mine = mode == 'mine';
    final linked = myAccount.isNotEmpty;
    final otherForm = _OtherAccountForm(
      formKey: formKey,
      controller: account,
      serviceType: serviceType,
      favorites: favorites,
      onServiceType: onServiceType,
      onPickFavorite: onPickFavorite,
      onRemoveFavorite: onRemoveFavorite,
    );
    if (!linked) {
      return AppCard(
        elevated: false,
        bordered: false,
        padding: EdgeInsets.zero,
        borderRadius: AppStyle.borderRadiusListCard,
        child: _ChoiceBlock(
          asset: 'assets/images/pay_bill/bank.png',
          label: 'home.pay_bill_other_account'.tr(),
          selected: true,
          showMark: false,
          child: otherForm,
        ),
      );
    }
    return AppCard(
      elevated: false,
      bordered: false,
      padding: EdgeInsets.zero,
      borderRadius: AppStyle.borderRadiusListCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ChoiceBlock(
            asset: 'assets/images/pay_bill/equity.png',
            label: 'home.pay_bill_my_account'.tr(),
            selected: mine,
            onTap: () => onMode('mine'),
            value: linked ? myAccount : 'home.pay_bill_no_linked'.tr(),
            valueMuted: !linked,
          ),
          const _SheetRule(),
          _ChoiceBlock(
            asset: 'assets/images/pay_bill/bank.png',
            label: 'home.pay_bill_other_account'.tr(),
            selected: mode == 'other',
            onTap: () => onMode('other'),
            child: mode == 'other' ? otherForm : null,
          ),
        ],
      ),
    );
  }
}

class _SheetRule extends StatelessWidget {
  const _SheetRule();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(
        height: 1,
        width: double.infinity,
        child: ColoredBox(color: AppColors.borderLight),
      ),
    );
  }
}

class _ChoiceBlock extends StatelessWidget {
  const _ChoiceBlock({
    required this.asset,
    required this.label,
    required this.selected,
    this.onTap,
    this.showMark = true,
    this.value,
    this.valueMuted = false,
    this.child,
  });

  final String asset;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool showMark;
  final String? value;
  final bool valueMuted;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: EdgeInsets.fromLTRB(14, 14, 14, child == null ? 14 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _ChoiceIcon(asset: asset),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.english(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: valueMuted
                          ? AppColors.textMuted
                          : (selected
                              ? AppColors.primary
                              : AppColors.textPrimary),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showMark) ...[
            const SizedBox(width: 8),
            _ChoiceMark(selected: selected),
          ],
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        onTap == null
            ? header
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: header,
              ),
        if (child != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: child,
          ),
      ],
    );
  }
}

class _ChoiceIcon extends StatelessWidget {
  const _ChoiceIcon({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: AppStyle.borderRadiusInput,
      ),
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(
          AppColors.primary,
          BlendMode.srcIn,
        ),
        child: Image.asset(
          asset,
          width: 22,
          height: 22,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

class _ChoiceMark extends StatelessWidget {
  const _ChoiceMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
          width: 1.5,
        ),
      ),
      child: selected
          ? Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}

class _OtherAccountForm extends StatelessWidget {
  const _OtherAccountForm({
    required this.formKey,
    required this.controller,
    required this.serviceType,
    required this.favorites,
    required this.onServiceType,
    required this.onPickFavorite,
    required this.onRemoveFavorite,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final String serviceType;
  final List<_FavoriteAccount> favorites;
  final ValueChanged<String> onServiceType;
  final ValueChanged<_FavoriteAccount> onPickFavorite;
  final ValueChanged<_FavoriteAccount> onRemoveFavorite;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'home.pay_bill_service'.tr(),
            style: AppTheme.english(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          _pair(),
          const SizedBox(height: 12),
          AppInput(
            controller: controller,
            label: 'home.pay_bill_account_number'.tr(),
            hint: 'home.pay_bill_account_hint'.tr(),
            textInputAction: TextInputAction.done,
            reserveErrorSpace: true,
            validator: (value) {
              final account = value?.trim() ?? '';
              if (account.isEmpty) {
                return 'broadband.validation.account_required'.tr();
              }
              if (account.length > 32) {
                return 'broadband.validation.account_max_length'.tr();
              }
              return null;
            },
          ),
          if (favorites.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'home.pay_bill_favorites'.tr(),
              style: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
            for (final item in favorites)
              _FavoriteRow(
                item: item,
                selected: controller.text.trim() == item.account &&
                    serviceType == item.serviceType,
                onTap: () => onPickFavorite(item),
                onRemove: () => onRemoveFavorite(item),
              ),
          ],
        ],
      ),
    );
  }

  Widget _pair() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: AppStyle.borderRadiusListCard,
        border: Border.all(color: AppColors.glassBorder, width: 0.6),
      ),
      child: Row(
        children: [
          Expanded(child: _choice('FTTH')),
          const SizedBox(width: 3),
          Expanded(child: _choice('CG')),
        ],
      ),
    );
  }

  Widget _choice(String value) {
    final selected = serviceType == value;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onServiceType(value),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: selected ? 8 : 0,
            sigmaY: selected ? 8 : 0,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.primaryLight.withValues(alpha: 0.72)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected
                    ? Colors.white.withValues(alpha: 0.7)
                    : Colors.transparent,
                width: 0.6,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  const Icon(LucideIcons.check,
                      size: 15, color: AppColors.primary),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    _serviceLabel(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.english(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteRow extends StatelessWidget {
  const _FavoriteRow({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.onRemove,
  });

  final _FavoriteAccount item;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: selected ? AppColors.primaryLight : AppColors.background,
        borderRadius: AppStyle.borderRadiusListCard,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.account,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.english(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color:
                          selected ? AppColors.primary : AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _serviceLabel(item.serviceType),
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                IconButton(
                  onPressed: onRemove,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 32, height: 32),
                  style: IconButton.styleFrom(
                    splashFactory: NoSplash.splashFactory,
                    overlayColor: Colors.transparent,
                  ),
                  icon: const Icon(LucideIcons.x,
                      size: 14, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfirmCard extends StatelessWidget {
  const _ConfirmCard({
    required this.quote,
    required this.showFavorite,
    required this.favorite,
    required this.onFavorite,
  });

  final PayBillQuote quote;
  final bool showFavorite;
  final bool favorite;
  final ValueChanged<bool> onFavorite;

  @override
  Widget build(BuildContext context) {
    return PayBillTicket(
      label: 'home.pay_bill_outstanding'.tr(),
      amount: quote.outstandingAmount,
      children: [
        ...payBillAccountLines(context, quote),
        if (showFavorite)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onFavorite(!favorite),
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Row(
                children: [
                  Icon(
                    favorite ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'home.pay_bill_favorite'.tr(),
                      style: AppTheme.english(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _PayConfirmWarning extends StatelessWidget {
  const _PayConfirmWarning();

  static const _red = Color(0xFFD90000);
  static const _soft = Color(0xFFFCE6E6);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _soft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(
                LucideIcons.triangle_alert,
                size: 15,
                color: _red,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'home.pay_bill_confirm_warning'.tr(),
                style: AppTheme.english(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _red,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemarkCard extends StatelessWidget {
  const _RemarkCard({
    required this.controller,
    this.serverError,
    this.onChanged,
  });

  static const maxLength = 100;

  final TextEditingController controller;
  final String? serverError;
  final VoidCallback? onChanged;

  String? _errorFor(String text) {
    if (text.runes.length > maxLength) {
      return 'home.pay_bill_remark_max_length'.tr();
    }
    final server = serverError?.trim();
    if (server != null && server.isNotEmpty) return server;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: false,
      bordered: false,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      borderRadius: AppStyle.borderRadiusListCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  LucideIcons.notebook_pen,
                  size: 14,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'home.pay_bill_remark'.tr(),
                style: AppTheme.english(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'home.pay_bill_remark_hint'.tr(),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.english(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const SizedBox(
            width: double.infinity,
            height: 1,
            child: ColoredBox(color: AppColors.borderLight),
          ),
          TextField(
            controller: controller,
            maxLines: 3,
            minLines: 2,
            textInputAction: TextInputAction.done,
            cursorColor: AppColors.primary,
            style: AppTheme.english(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
            onChanged: (_) => onChanged?.call(),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              counterText: '',
              hintText: 'home.pay_bill_remark_placeholder'.tr(),
              hintStyle: AppTheme.english(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.textMuted,
              ),
              contentPadding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final used = value.text.runes.length;
              final error = _errorFor(value.text);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (used > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$used/$maxLength',
                        style: AppTheme.english(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: used > maxLength
                              ? AppColors.error
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        error,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.fieldError(),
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

String _payBillFailureBody(Object error) {
  if (error is ApiException && error.code == MessageCodes.ftthRefunded) {
    return MessageCodes.locKeyBody(MessageCodes.ftthRefunded).tr();
  }
  return apiErrorText(error);
}

String _serviceLabel(String value) => value == 'CG' ? 'CG Router' : value;
