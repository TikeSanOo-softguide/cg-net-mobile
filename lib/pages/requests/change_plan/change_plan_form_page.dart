import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/app_spinner/app_spinner.dart';
import '../../../components/app_choice_chip/app_choice_chip.dart';
import '../../../components/app_date_picker/app_compact_date_picker.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/app_select/app_select_dropdown.dart';
import '../../../core/network/api_message_modal.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/max_length_limiter.dart';
import '../../../core/utils/phone_number.dart';
import '../../../data/pay_bill/pay_bill_repository.dart';
import '../../../models/requests/change_plan/change_plan_request_model.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';
import '../../../models/user_model/user_model.dart';
import '../../home/home/bound_broadband.dart';
import '../../home/home/bound_broadband_provider.dart';
import '../../profile/profile/profile_controller.dart';
import 'change_plan_controller.dart';
import '../installation_application/installation_application_controller.dart';
import '../installation_application/installation_plan_catalog.dart';
import '../installation_application/installation_wizard_scaffold.dart';

class ChangePlanFormPage extends ConsumerStatefulWidget {
  const ChangePlanFormPage({super.key, this.initialRequest});

  final ChangePlanRequestModel? initialRequest;

  @override
  ConsumerState<ChangePlanFormPage> createState() => _ChangePlanFormPageState();
}

class _ChangePlanFormPageState extends ConsumerState<ChangePlanFormPage>
    with ApiFieldErrorsMixin<ChangePlanFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameFieldKey = GlobalKey<FormFieldState<String>>();
  final _phoneFieldKey = GlobalKey<FormFieldState<String>>();
  final _dateFieldKey = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _noteController;
  late final TextEditingController _dateController;
  late final ProviderSubscription<BoundBroadband?> _accountSubscription;
  late String _formAccountNumber;
  DateTime? _preferredDate;
  int _step = 1;
  AutovalidateMode _contactAutovalidate = AutovalidateMode.disabled;
  String _serviceType = 'FTTH';
  String? _productLine;
  int? _speedMbps;
  int? _monthCycle;
  List<InstallationApplicationOption> _packages = const [];
  bool _loadingOptions = true;
  bool _optionsFailed = false;
  bool _loadingAccountPlan = true;
  PayBillQuote? _accountPlan;
  int _accountPlanSequence = 0;
  int _productLoadSequence = 0;
  int _accountChangeSequence = 0;

  String _requiredMessage(String fieldKey) {
    return 'requests.required_field'.tr(namedArgs: {'field': fieldKey.tr()});
  }

  String _normalizedServiceType(String? serviceType) {
    final normalized = serviceType?.trim().toUpperCase();
    return normalized == 'CG' || normalized == 'CG ROUTER' ? 'CG' : 'FTTH';
  }

  String? _validateContactPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return _requiredMessage('requests.phone');
    }
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return 'login.phone_invalid'.tr();

    final normalized = PhoneNumber.normalize(value);
    if (normalized == null || !PhoneNumber.isSupported(normalized)) {
      return 'login.phone_invalid'.tr();
    }
    return apiFieldError('contact_phone');
  }

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileControllerProvider);
    final bound = ref.read(boundBroadbandProvider);
    final initial = widget.initialRequest;
    _formAccountNumber = (initial?.broadbandAccountNumber ??
            bound?.account ??
            profile.accountNumber)
        .trim();
    _nameController =
        TextEditingController(text: initial?.contactName ?? profile.fullName);
    _phoneController = TextEditingController(
      text: initial == null
          ? profile.displayPhone
          : UserProfileModel.formatLocalPhone(initial.contactPhone),
    );
    _noteController = TextEditingController(text: initial?.note ?? '');
    _preferredDate = initial?.preferredDate;
    _dateController = TextEditingController(
      text: _preferredDate == null
          ? ''
          : DateFormat('yyyy/MM/dd').format(_preferredDate!),
    );
    final serviceType =
        initial?.serviceType ?? bound?.serviceType ?? profile.serviceType;
    _serviceType = _normalizedServiceType(serviceType);
    _accountSubscription = ref.listenManual(
      boundBroadbandProvider,
      (_, next) {
        final account =
            (next?.account ?? ref.read(profileControllerProvider).accountNumber)
                .trim();
        final nextServiceType = next?.serviceType ??
            ref.read(profileControllerProvider).serviceType;
        if (account == _formAccountNumber) return;
        _formAccountNumber = account;
        _accountChangeSequence++;
        if (initial != null) {
          Navigator.of(context).maybePop();
          return;
        }
        _clearFormForAccount(nextServiceType);
      },
    );
    Future.microtask(() async {
      final accountChangeSequence = _accountChangeSequence;
      await ref.read(profileControllerProvider.notifier).fetchProfile();
      if (!mounted) return;
      final profile = ref.read(profileControllerProvider);
      if (initial == null &&
          accountChangeSequence == _accountChangeSequence &&
          _nameController.text.trim().isEmpty &&
          profile.fullName.isNotEmpty) {
        _nameController.text = profile.fullName;
      }
      if (initial == null &&
          accountChangeSequence == _accountChangeSequence &&
          _phoneController.text.trim().isEmpty &&
          profile.phone.isNotEmpty) {
        _phoneController.text = profile.displayPhone;
      }
      final activeServiceType =
          ref.read(boundBroadbandProvider)?.serviceType ?? profile.serviceType;
      if (initial == null &&
          accountChangeSequence == _accountChangeSequence &&
          (activeServiceType == 'CG' ||
              activeServiceType == 'CG Router' ||
              activeServiceType == 'FTTH')) {
        _serviceType = _normalizedServiceType(activeServiceType);
      }
      await _loadProducts();
      await _loadAccountPlan();
      if (mounted && initial != null) {
        setState(() => _restoreProductSelection(initial));
      }
    });
  }

  @override
  void dispose() {
    _accountSubscription.close();
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _clearFormForAccount(String? serviceType) {
    clearAllApiFieldErrors();
    _formKey.currentState?.reset();
    _nameController.clear();
    _phoneController.clear();
    _noteController.clear();
    _dateController.clear();
    setState(() {
      _preferredDate = null;
      _step = 1;
      _contactAutovalidate = AutovalidateMode.disabled;
      _serviceType = _normalizedServiceType(serviceType);
      _productLine = null;
      _speedMbps = null;
      _monthCycle = null;
      _packages = const [];
      _loadingOptions = true;
      _optionsFailed = false;
      _accountPlan = null;
      _loadingAccountPlan = true;
    });
    _loadProducts();
    _loadAccountPlan();
  }

  Future<void> _loadAccountPlan() async {
    final sequence = ++_accountPlanSequence;
    final bound = ref.read(boundBroadbandProvider);
    final profile = ref.read(profileControllerProvider);
    final account = (bound?.account ?? profile.accountNumber).trim();
    final rawType = (bound?.serviceType ?? profile.serviceType ?? '').trim();
    final serviceType = rawType == 'CG' || rawType == 'CG Router'
        ? 'CG'
        : rawType == 'FTTH'
            ? 'FTTH'
            : '';
    if (account.isEmpty || (serviceType != 'FTTH' && serviceType != 'CG')) {
      if (!mounted || sequence != _accountPlanSequence) return;
      setState(() {
        _accountPlan = null;
        _loadingAccountPlan = false;
      });
      return;
    }
    if (mounted) setState(() => _loadingAccountPlan = true);
    try {
      final quote = await ref.read(payBillRepositoryProvider).check(
            accountNumber: account,
            serviceType: serviceType,
          );
      if (!mounted || sequence != _accountPlanSequence) return;
      setState(() {
        _accountPlan = quote;
        _loadingAccountPlan = false;
      });
    } catch (_) {
      if (!mounted || sequence != _accountPlanSequence) return;
      setState(() => _loadingAccountPlan = false);
    }
  }

  Map<String, dynamic> _currentPackageDetail(UserProfileModel profile) {
    final quote = _accountPlan;
    if (quote == null) {
      return _hasBroadbandPlan(profile)
          ? ChangePlanRequestModel.currentDetailFrom(profile)
          : (widget.initialRequest?.currentPackageDetail ??
              ChangePlanRequestModel.currentDetailFrom(profile));
    }
    final detail = ChangePlanRequestModel.currentDetailFrom(
      profile.copyWith(
        productLine: quote.productLine.trim().isNotEmpty
            ? quote.productLine
            : profile.productLine,
        productLineEn: quote.productLineEn.trim().isNotEmpty
            ? quote.productLineEn
            : profile.productLineEn,
        productLineMy: quote.productLineMy.trim().isNotEmpty
            ? quote.productLineMy
            : profile.productLineMy,
        productLineZh: quote.productLineZh.trim().isNotEmpty
            ? quote.productLineZh
            : profile.productLineZh,
        productName: quote.productName.trim().isNotEmpty
            ? quote.productName
            : profile.productName,
        productNameEn: quote.productNameEn.trim().isNotEmpty
            ? quote.productNameEn
            : profile.productNameEn,
        productNameMy: quote.productNameMy.trim().isNotEmpty
            ? quote.productNameMy
            : profile.productNameMy,
        productNameZh: quote.productNameZh.trim().isNotEmpty
            ? quote.productNameZh
            : profile.productNameZh,
        productSpeed: quote.productSpeed.trim().isNotEmpty
            ? quote.productSpeed
            : profile.productSpeed,
        productPrice: quote.productPrice > 0
            ? quote.productPrice.toString()
            : profile.productPrice,
      ),
    );
    if (quote.monthCycle <= 0) return detail;
    final unit =
        quote.monthCycleUnit.trim().isEmpty ? '月' : quote.monthCycleUnit;
    detail['term'] = {
      if (!unit.contains('天')) 'months': quote.monthCycle,
      'cycle': quote.monthCycle,
      'cycle_unit': unit,
    };
    return detail;
  }

  InstallationApplicationOption? get _matchedProduct => matchedProduct(
        products: _packages,
        productLine: _productLine,
        speedMbps: _speedMbps,
        monthCycle: _monthCycle,
      );

  void _restoreProductSelection(ChangePlanRequestModel request) {
    final networkName = request.newPackageDetail['network_name'];
    final productLine = networkName is Map
        ? networkName['en']?.toString() ??
            networkName['my']?.toString() ??
            networkName['zh']?.toString()
        : networkName?.toString();
    final speedDetail = request.newPackageDetail['speed'];
    final speed = speedDetail is Map
        ? int.tryParse(speedDetail['mbps']?.toString() ?? '')
        : null;
    final termDetail = request.newPackageDetail['term'];
    final cycle = termDetail is Map
        ? int.tryParse(
            (termDetail['cycle'] ?? termDetail['months'])?.toString() ?? '',
          )
        : null;

    if (productLine == null || speed == null || cycle == null) return;
    final product = matchedProduct(
      products: _packages,
      productLine: productLine,
      speedMbps: speed,
      monthCycle: cycle,
    );
    if (product == null) return;
    _productLine = providerLineOf(product);
    _speedMbps = productSpeedMbps(product);
    _monthCycle = product.monthCycle;
  }

  Future<void> _loadProducts() async {
    final sequence = ++_productLoadSequence;
    setState(() {
      _loadingOptions = true;
      _optionsFailed = false;
    });
    try {
      final options = await ref
          .read(installationApplicationControllerProvider.notifier)
          .fetchProducts(_serviceType);
      if (!mounted || sequence != _productLoadSequence) return;
      setState(() {
        _packages = options;
        _loadingOptions = false;
        _optionsFailed = false;
      });
    } catch (error) {
      if (!mounted || sequence != _productLoadSequence) return;
      setState(() => _loadingOptions = false);
      final retry = await showApiMessageModal(context, error);
      if (!mounted || sequence != _productLoadSequence) return;
      if (retry) {
        await _loadProducts();
        return;
      }
      setState(() => _optionsFailed = true);
    }
  }

  Future<void> _selectServiceType(String type) async {
    if (_serviceType == type) return;
    setState(() {
      _serviceType = type;
      _productLine = null;
      _speedMbps = null;
      _monthCycle = null;
    });
    await _loadProducts();
  }

  void _selectProvider(String productLine) {
    setState(() {
      _productLine = productLine;
      _speedMbps = null;
      _monthCycle = null;
    });
  }

  void _selectSpeed(int speedMbps) {
    setState(() {
      _speedMbps = speedMbps;
      final cycles = availableCycles(_packages, _productLine ?? '', speedMbps);
      if (_monthCycle != null && !cycles.contains(_monthCycle)) {
        _monthCycle = null;
      }
    });
  }

  Future<void> _selectDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initial = _preferredDate == null || _preferredDate!.isBefore(today)
        ? today
        : _preferredDate!;
    final picked = await showAppCompactDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );
    if (picked == null || !mounted) return;
    setState(() => _preferredDate = picked);
    final formattedDate = DateFormat('yyyy/MM/dd').format(picked);
    _dateController.text = formattedDate;
    clearApiFieldError('preferred_date', key: _dateFieldKey);
    _dateFieldKey.currentState?.didChange(formattedDate);
    _dateFieldKey.currentState?.validate();
  }

  void _goBack() {
    if (_step <= 1) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _step -= 1);
  }

  bool _hasBroadbandPlan(UserProfileModel profile) {
    return profile.productLine.trim().isNotEmpty ||
        profile.productName.trim().isNotEmpty ||
        profile.productSpeed.trim().isNotEmpty;
  }

  Future<void> _continue() async {
    if (_step == 1) {
      if (_matchedProduct == null) return;
      setState(() => _step = 2);
      return;
    }
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      setState(() => _contactAutovalidate = AutovalidateMode.onUserInteraction);
      return;
    }
    if (ref.read(changePlanControllerProvider).isSubmitting) return;
    final product = _matchedProduct;
    if (product == null || _preferredDate == null) return;

    final profile = ref.read(profileControllerProvider);
    final initial = widget.initialRequest;
    final normalizedPhone = PhoneNumber.normalize(_phoneController.text);
    if (normalizedPhone == null || !PhoneNumber.isSupported(normalizedPhone)) {
      return;
    }
    final request = ChangePlanRequestModel(
      id: initial?.id ?? '',
      userId: initial?.userId ?? int.tryParse(profile.id) ?? 0,
      broadbandAccountNumber: initial?.broadbandAccountNumber ??
          ref.read(boundBroadbandProvider)?.account ??
          profile.accountNumber,
      serviceType: _serviceType,
      currentPackageDetail: _currentPackageDetail(profile),
      newPackageDetail: ChangePlanRequestModel.newDetailFrom(product),
      preferredDate: _preferredDate,
      contactName: _nameController.text.trim(),
      contactPhone: normalizedPhone,
      note: _noteController.text.trim(),
    );

    try {
      final saved = await LoadingHelper.runWithLoading(
        () => ref
            .read(changePlanControllerProvider.notifier)
            .saveRequest(request),
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) return;
      final handledInline = handleApiError(
        error,
        fields: {
          'contact_name': _nameFieldKey,
          'contact_phone': _phoneFieldKey,
          'preferred_date': _dateFieldKey,
        },
      );
      if (!handledInline &&
          await showApiErrorModal(context, error) &&
          mounted) {
        await _continue();
      }
    }
  }

  String _points(double amount) {
    return '${NumberFormat('#,##0').format(amount)} ${'topup.pts'.tr()}';
  }

  String _periodLabel(int cycle, String unit) {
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

  @override
  Widget build(BuildContext context) {
    final product = _matchedProduct;
    final barTitle = widget.initialRequest == null
        ? 'changePlan.new_request'.tr()
        : 'changePlan.edit_request'.tr();

    return PopScope(
      canPop: _step <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _step <= 1) return;
        setState(() => _step -= 1);
      },
      child: InstallationWizardScaffold(
        step: _step,
        totalSteps: 2,
        barTitle: barTitle,
        title: '',
        description: '',
        stepLabels: const [
          'changePlan.current_plan',
          'changePlan.contact',
        ],
        actionLabel: _step == 1 ? 'common.continue'.tr() : 'common.submit'.tr(),
        actionEnabled: _step == 1
            ? !_loadingOptions && product != null
            : !ref.watch(changePlanControllerProvider).isSubmitting,
        onAction: _continue,
        onBack: _goBack,
        onStepSelected: (step) {
          if (step < _step) setState(() => _step = step);
        },
        child:
            _step == 1 ? _buildPlanStep(product) : _buildContactStep(product),
      ),
    );
  }

  Widget _buildPlanStep(InstallationApplicationOption? product) {
    final profile = ref.watch(profileControllerProvider);
    final providers = availableProviderLines(_packages);
    final speeds = _productLine == null
        ? const <int>[]
        : availableSpeeds(_packages, _productLine!);
    final cycles = _productLine == null || _speedMbps == null
        ? const <int>[]
        : availableCycles(_packages, _productLine!, _speedMbps!);

    const cardPadding = EdgeInsets.fromLTRB(
      AppStyle.spaceLg,
      AppStyle.spaceLg,
      AppStyle.spaceLg,
      AppStyle.spaceXl,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          elevated: false,
          bordered: false,
          borderRadius: AppStyle.borderRadiusListCard,
          padding: cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionLabel(label: 'changePlan.current_plan'.tr()),
              const SizedBox(height: AppStyle.spaceSm),
              _CurrentPackageSummary(
                profile: profile,
                accountPlan: _accountPlan,
                loading: _loadingAccountPlan,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppStyle.spaceXl),
        _SectionLabel(label: 'changePlan.select_plan'.tr()),
        const SizedBox(height: AppStyle.spaceSm),
        AppCard(
          elevated: false,
          bordered: false,
          borderRadius: AppStyle.borderRadiusListCard,
          padding: cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionLabel(
                label: 'installationApplication.service_type'.tr(),
              ),
              const SizedBox(height: AppStyle.spaceSm),
              _ServiceTypeSwitch(
                value: _serviceType,
                enabled: !_loadingOptions,
                onChanged: _selectServiceType,
              ),
              if (_loadingOptions)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppStyle.spaceXl),
                  child: Center(
                    child: AppSpinner(size: 28, color: AppColors.primary),
                  ),
                )
              else if (_optionsFailed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Center(
                    child: OfflineRetryButton(onPressed: _loadProducts),
                  ),
                )
              else if (_packages.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'installationApplication.options_unavailable'.tr(),
                    textAlign: TextAlign.center,
                    style: AppTheme.body(color: AppColors.textMuted),
                  ),
                )
              else ...[
                const SizedBox(height: AppStyle.spaceXl),
                _SectionLabel(
                  label: 'installationApplication.network_provider'.tr(),
                ),
                const SizedBox(height: AppStyle.spaceSm),
                AppSelectDropdown<String>(
                  value: _productLine,
                  hint: 'installationApplication.select_provider'.tr(),
                  options: providers
                      .map(
                        (line) => AppSelectOption(
                          value: line,
                          label: providerLineLabel(
                            _packages,
                            line,
                            context.locale.languageCode,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (line) {
                    if (line != null) _selectProvider(line);
                  },
                ),
                const SizedBox(height: AppStyle.spaceMd),
                _SectionLabel(
                  label: 'installationApplication.internet_speed'.tr(),
                ),
                const SizedBox(height: AppStyle.spaceSm),
                if (_productLine == null)
                  Text(
                    'installationApplication.choose_provider_first'.tr(),
                    style: AppTheme.caption(),
                  )
                else
                  AppChoiceGrid(
                    columns: 3,
                    children: speeds
                        .map(
                          (speed) => AppChoiceChip(
                            label: 'installationApplication.speed_mbps'.tr(
                              namedArgs: {'speed': '$speed'},
                            ),
                            selected: speed == _speedMbps,
                            onTap: () => _selectSpeed(speed),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: AppStyle.spaceXl),
                _SectionLabel(
                  label: 'installationApplication.billing_period'.tr(),
                ),
                const SizedBox(height: AppStyle.spaceSm),
                if (_speedMbps == null)
                  Text(
                    'installationApplication.choose_speed_first'.tr(),
                    style: AppTheme.caption(),
                  )
                else
                  AppChoiceGrid(
                    columns: 3,
                    children: cycles
                        .map(
                          (cycle) => AppChoiceChip(
                            label: _periodLabel(
                              cycle,
                              cycleUnitFor(
                                products: _packages,
                                productLine: _productLine!,
                                speedMbps: _speedMbps!,
                                monthCycle: cycle,
                              ),
                            ),
                            selected: cycle == _monthCycle,
                            onTap: () => setState(() => _monthCycle = cycle),
                          ),
                        )
                        .toList(),
                  ),
                if (product != null) ...[
                  const SizedBox(height: AppStyle.spaceXl),
                  _SectionLabel(
                    label: 'installationApplication.selected_package'.tr(),
                  ),
                  const SizedBox(height: AppStyle.spaceSm),
                  _SelectedPackageSummary(
                    provider: product.lineLabelFor(context.locale.languageCode),
                    speed: 'installationApplication.speed_mbps'.tr(
                      namedArgs: {'speed': '${productSpeedMbps(product)}'},
                    ),
                    price: _points(product.productPrice),
                    period: _periodLabel(
                      product.monthCycle,
                      product.monthCycleUnit,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContactStep(InstallationApplicationOption? product) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          elevated: false,
          bordered: false,
          borderRadius: AppStyle.borderRadiusListCard,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Form(
            key: _formKey,
            autovalidateMode: _contactAutovalidate,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppInput(
                  controller: _nameController,
                  label: '${'requests.contact_name'.tr()} *',
                  hint: 'requests.contact_name_hint'.tr(),
                  prefixIcon: LucideIcons.user,
                  textInputAction: TextInputAction.next,
                  maxLength: 30,
                  inputFormatters: [maxLengthLimiter(30)],
                  formFieldKey: _nameFieldKey,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return _requiredMessage('requests.contact_name');
                    }
                    return apiFieldError('contact_name');
                  },
                  onChanged: (_) => clearApiFieldError(
                    'contact_name',
                    key: _nameFieldKey,
                  ),
                ),
                const SizedBox(height: AppStyle.spaceXs),
                AppInput(
                  controller: _phoneController,
                  label: '${'requests.phone'.tr()} *',
                  hint: 'requests.phone_hint'.tr(),
                  prefixIcon: LucideIcons.phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  maxLength: 16,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    maxLengthLimiter(16),
                  ],
                  formFieldKey: _phoneFieldKey,
                  validator: _validateContactPhone,
                  onChanged: (_) {
                    clearApiFieldError(
                      'contact_phone',
                      key: _phoneFieldKey,
                    );
                    _phoneFieldKey.currentState?.validate();
                  },
                ),
                const SizedBox(height: AppStyle.spaceXs),
                AppInput(
                  controller: _dateController,
                  label: '${'changePlan.preferred_date'.tr()} *',
                  hint: 'requests.choose_date'.tr(),
                  formFieldKey: _dateFieldKey,
                  readOnly: true,
                  onTap: _selectDate,
                  suffix: AppInput.iconChip(
                    icon: LucideIcons.calendar_days,
                    onTap: _selectDate,
                  ),
                  validator: (_) {
                    if (_preferredDate == null) {
                      return _requiredMessage('changePlan.preferred_date');
                    }
                    return apiFieldError('preferred_date');
                  },
                ),
                const SizedBox(height: AppStyle.spaceXs),
                AppInput(
                  controller: _noteController,
                  label: 'requests.note'.tr(),
                  hint: 'requests.note_hint'.tr(),
                  prefixIcon: LucideIcons.notebook_pen,
                  maxLines: 2,
                  maxLength: 255,
                  inputFormatters: [maxLengthLimiter(255)],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppStyle.spaceXl),
        _SectionLabel(label: 'changePlan.detail'.tr()),
        const SizedBox(height: AppStyle.spaceSm),
        AppCard(
          elevated: false,
          bordered: false,
          borderRadius: AppStyle.borderRadiusListCard,
          padding: const EdgeInsets.fromLTRB(
            AppStyle.spaceLg,
            AppStyle.spaceLg,
            AppStyle.spaceLg,
            AppStyle.spaceXl,
          ),
          child: product == null
              ? Text(
                  'changePlan.select_plan'.tr(),
                  style: AppTheme.body(color: AppColors.textMuted),
                )
              : _SelectedPackageSummary(
                  provider: product.lineLabelFor(context.locale.languageCode),
                  speed: 'installationApplication.speed_mbps'.tr(
                    namedArgs: {'speed': '${productSpeedMbps(product)}'},
                  ),
                  price: _points(product.productPrice),
                  period: _periodLabel(
                    product.monthCycle,
                    product.monthCycleUnit,
                  ),
                ),
        ),
      ],
    );
  }
}

class _CurrentPackageSummary extends StatelessWidget {
  const _CurrentPackageSummary({
    required this.profile,
    required this.accountPlan,
    required this.loading,
  });

  final UserProfileModel profile;
  final PayBillQuote? accountPlan;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final quote = accountPlan;
    final locale = context.locale.languageCode;
    final quotedLine = quote?.productLineFor(locale) ?? '';
    final line =
        quotedLine.isNotEmpty ? quotedLine : profile.productLineFor(locale);
    final quotedName = quote?.productNameFor(locale) ?? '';
    final name =
        quotedName.isNotEmpty ? quotedName : profile.productNameFor(locale);
    final network = line.isNotEmpty ? line : name;
    final speedSource = (quote?.productSpeed ?? profile.productSpeed).trim();
    final speed = RegExp(r'\d+').firstMatch(speedSource)?.group(0) ?? '';
    final price = quote != null && quote.productPrice > 0
        ? quote.productPrice
        : num.tryParse(profile.productPrice.trim());
    final cycle = quote != null && quote.monthCycle > 0
        ? quote.monthCycle
        : ChangePlanRequestModel.accountTermMonths(name);
    final unit = quote != null && quote.monthCycle > 0
        ? (quote.monthCycleUnit.trim().isEmpty ? '月' : quote.monthCycleUnit)
        : '月';
    final hasPlan = network.isNotEmpty || speed.isNotEmpty || price != null;

    if (!hasPlan) {
      if (loading) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Center(child: AppSpinner(size: 28, color: AppColors.primary)),
        );
      }
      return Text(
        'changePlan.no_current_plan'.tr(),
        style: AppTheme.body(color: AppColors.textMuted),
      );
    }

    final isDay = unit.contains('天');
    final period = cycle == null
        ? '—'
        : isDay
            ? (cycle == 1
                ? 'installationApplication.period_day_1'.tr()
                : 'installationApplication.period_day_n'.tr(
                    namedArgs: {'count': '$cycle'},
                  ))
            : (cycle == 1
                ? 'installationApplication.period_1'.tr()
                : 'installationApplication.period_n'.tr(
                    namedArgs: {'count': '$cycle'},
                  ));

    return _SelectedPackageSummary(
      provider: network.isEmpty ? '—' : network,
      speed: speed.isEmpty
          ? '—'
          : 'installationApplication.speed_mbps'.tr(
              namedArgs: {'speed': speed},
            ),
      price: price == null
          ? '—'
          : '${NumberFormat('#,##0').format(price)} ${'topup.pts'.tr()}',
      period: period,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: AppTheme.body(weight: FontWeight.w700).copyWith(fontSize: 13),
        ),
      ],
    );
  }
}

class _ServiceTypeSwitch extends StatelessWidget {
  const _ServiceTypeSwitch({
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AppChoiceGrid(
      children: [
        AppChoiceChip(
          icon: LucideIcons.wifi,
          label: 'FTTH',
          selected: value == 'FTTH',
          enabled: enabled,
          onTap: () => onChanged('FTTH'),
        ),
        AppChoiceChip(
          icon: LucideIcons.router,
          label: 'installationApplication.cg_router'.tr(),
          selected: value == 'CG',
          enabled: enabled,
          onTap: () => onChanged('CG'),
        ),
      ],
    );
  }
}

class _SelectedPackageSummary extends StatelessWidget {
  const _SelectedPackageSummary({
    required this.provider,
    required this.speed,
    required this.price,
    required this.period,
  });

  final String provider;
  final String speed;
  final String price;
  final String period;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _SummaryRow(
            label: 'installationApplication.network_provider'.tr(),
            value: provider,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: 'installationApplication.internet_speed'.tr(),
            value: speed,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: 'installationApplication.billing_period'.tr(),
            value: period,
          ),
          const SizedBox(height: 8),
          _SummaryRow(
            label: 'installationApplication.package_price'.tr(),
            value: price,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 108,
          child: Text(label, style: AppTheme.caption()),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.body(
              weight: FontWeight.w600,
              color: AppColors.primary,
            ).copyWith(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
