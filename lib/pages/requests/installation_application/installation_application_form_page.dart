import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/app_photo_picker/app_photo_picker.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/app_spinner/app_spinner.dart';
import '../../../components/app_choice_chip/app_choice_chip.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/app_select/app_select_dropdown.dart';
import '../../../core/network/api_message_modal.dart';
import '../../../core/router/slide_page.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/max_length_limiter.dart';
import '../../../core/router/app_navigation.dart';
import '../../../data/requests/installation_application/installation_application_repository.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';
import 'installation_application_controller.dart';
import 'installation_current_location.dart';
import 'installation_location_picker_page.dart';
import 'installation_plan_catalog.dart';
import 'installation_request_draft.dart';
import 'installation_wizard_scaffold.dart';

class InstallationApplicationFormPage extends ConsumerStatefulWidget {
  const InstallationApplicationFormPage({
    super.key,
    this.initialQuantity,
  });

  final int? initialQuantity;

  @override
  ConsumerState<InstallationApplicationFormPage> createState() =>
      _InstallationApplicationFormPageState();
}

class _InstallationApplicationFormPageState
    extends ConsumerState<InstallationApplicationFormPage>
    with
        ApiFieldErrorsMixin<InstallationApplicationFormPage>,
        WidgetsBindingObserver {
  final _nameFieldKey = GlobalKey<FormFieldState<String>>();
  final _phoneFieldKey = GlobalKey<FormFieldState<String>>();
  final _addressFieldKey = GlobalKey<FormFieldState<String>>();
  final _locationFieldKey = GlobalKey<FormFieldState<String>>();
  final _noteFieldKey = GlobalKey<FormFieldState<String>>();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _noteController;
  late final TextEditingController _quantityController;
  late final TextEditingController _locationController;
  int _step = 1;
  List<InstallationApplicationOption> _packages = const [];
  bool _loadingOptions = true;
  bool _optionsFailed = false;
  String _serviceType = 'FTTH';
  String? _productLine;
  int? _speedMbps;
  int? _monthCycle;
  AutovalidateMode _customerAutovalidate = AutovalidateMode.disabled;
  InstallationLocationSource? _locationSource;
  LatLng? _selectedLocation;
  bool _resolvingLocationName = false;
  String? _locationNameWarning;
  int _locationNameRequestId = 0;
  bool _loadingLocation = false;
  String? _locationError;
  InstallationLocationFailure? _locationFailure;
  double? _accuracyMeters;
  DateTime? _capturedAt;
  bool _recoverLocationOnResume = false;
  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _selectedPhotos = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final draft = ref.read(installationRequestDraftProvider);
    _selectedPhotos.addAll(
      draft.photos
          .map((photo) =>
              (photo['image_url'] ?? photo['url'] ?? photo['path'])?.toString())
          .whereType<String>()
          .where((path) => path.trim().isNotEmpty)
          .take(1)
          .map(XFile.new),
    );
    _nameController = TextEditingController(text: draft.fullName);
    _phoneController = TextEditingController(text: draft.phone);
    _addressController = TextEditingController(text: draft.address);
    _noteController = TextEditingController(text: draft.note ?? '');
    _quantityController = TextEditingController(
      text: widget.initialQuantity?.toString() ?? '',
    );
    _locationSource = draft.locationSource;
    _locationController = TextEditingController(
      text: installationLocationLabelForSubmit(draft.locationLabel) ?? '',
    );
    _accuracyMeters = draft.accuracyMeters;
    _capturedAt = draft.capturedAt;
    if (draft.latitude != null && draft.longitude != null) {
      _selectedLocation = LatLng(draft.latitude!, draft.longitude!);
      if (draft.locationLabel.trim().isEmpty) {
        _resolvingLocationName = true;
        final location = _selectedLocation!;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_resolveLocationName(location));
        });
      }
    }
    Future.microtask(() {
      _loadProducts();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _noteController.dispose();
    _quantityController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_recoverLocationOnResume) {
      return;
    }
    _recoverLocationOnResume = false;
    unawaited(_selectCurrentLocation());
  }

  Future<void> _pickInstallationPhoto() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.all(AppStyle.spaceLg),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading:
                    const Icon(LucideIcons.camera, color: AppColors.primary),
                title: Text(context.tr('Camera') != 'Camera'
                    ? context.tr('Camera')
                    : 'Camera'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading:
                    const Icon(LucideIcons.image, color: AppColors.primary),
                title: Text(context.tr('Gallery') != 'Gallery'
                    ? context.tr('Gallery')
                    : 'Gallery'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final photo = await _imagePicker.pickImage(
      source: source,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (photo == null || !mounted) return;

    setState(() {
      _selectedPhotos
        ..clear()
        ..add(photo);
    });
    ref.read(installationRequestDraftProvider.notifier).setPhotos([
      {'image_url': photo.path}
    ]);
  }

  void _removeInstallationPhoto(int index) {
    setState(() => _selectedPhotos.removeAt(index));
    ref.read(installationRequestDraftProvider.notifier).setPhotos([]);
  }

  bool get _accuracyBlocksSubmit {
    final meters = _accuracyMeters;
    if (_locationSource != InstallationLocationSource.current ||
        meters == null) {
      return false;
    }
    return installationAccuracyBand(meters) == InstallationAccuracyBand.retry;
  }

  bool get _hasLocationInput =>
      _locationSource != null || _selectedLocation != null;

  bool get _hasResolvedLocation {
    if (_loadingLocation || _resolvingLocationName) return false;
    if (_selectedLocation == null || _locationFailure != null) return false;
    if (_accuracyBlocksSubmit) return false;
    return true;
  }

  /// Optional location: empty is fine. Only block a bad/incomplete selection.
  bool get _locationBlocksContinue {
    if (!_hasLocationInput) return false;
    if (_accuracyBlocksSubmit) return true;
    if (_loadingLocation || _resolvingLocationName) return true;
    return false;
  }

  String? _locationFieldError(String? value) {
    if (_locationError != null && _locationError!.trim().isNotEmpty) {
      return _locationError;
    }
    if (_accuracyBlocksSubmit) {
      return 'installationApplication.location_accuracy_retry'.tr(
        namedArgs: {'meters': _accuracyMeters!.round().toString()},
      );
    }
    // Location is optional when nothing was chosen.
    if (!_hasLocationInput) return null;
    if (_loadingLocation || _resolvingLocationName) return null;
    if (_selectedLocation == null) {
      return 'installationApplication.location_required'.tr();
    }
    return null;
  }

  void _clearLocationSelection() {
    ref.read(installationRequestDraftProvider.notifier).clearLocation();
    setState(() {
      _locationSource = null;
      _selectedLocation = null;
      _accuracyMeters = null;
      _locationError = null;
      _locationFailure = null;
      _locationNameWarning = null;
      _loadingLocation = false;
      _resolvingLocationName = false;
    });
    _setLocationLabel('');
  }

  InstallationApplicationOption? get _matchedProduct => matchedProduct(
        products: _packages,
        productLine: _productLine,
        speedMbps: _speedMbps,
        monthCycle: _monthCycle,
        productId: ref.read(installationRequestDraftProvider).productId,
      );

  void _syncDraft() {
    final product = _matchedProduct;
    final notifier = ref.read(installationRequestDraftProvider.notifier);
    if (product == null) {
      notifier.clearProduct();
      return;
    }
    notifier.setProduct(product);
  }

  Future<void> _selectServiceType(String type) async {
    if (_serviceType == type) return;
    ref.read(installationRequestDraftProvider.notifier).setServiceType(type);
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncDraft();
    });
  }

  void _selectSpeed(int speedMbps) {
    setState(() {
      _speedMbps = speedMbps;
      final cycles = availableCycles(
        _packages,
        _productLine ?? '',
        speedMbps,
      );
      if (_monthCycle != null && !cycles.contains(_monthCycle)) {
        _monthCycle = null;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncDraft();
    });
  }

  void _selectCycle(int monthCycle) {
    setState(() => _monthCycle = monthCycle);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncDraft();
    });
  }

  void _restoreFromDraft() {
    final draft = ref.read(installationRequestDraftProvider);
    final product = _packages.cast<InstallationApplicationOption?>().firstWhere(
          (item) => item?.productId == draft.productId,
          orElse: () => null,
        );
    if (product == null) return;
    _productLine = providerLineOf(product);
    _speedMbps = productSpeedMbps(product);
    _monthCycle = product.monthCycle;
  }

  Future<void> _loadProducts() async {
    final serviceType = ref.read(installationRequestDraftProvider).serviceType;
    _serviceType = serviceType == 'CG' ? 'CG' : 'FTTH';
    setState(() {
      _loadingOptions = true;
      _optionsFailed = false;
    });
    try {
      final options = await ref
          .read(installationApplicationControllerProvider.notifier)
          .fetchProducts(_serviceType);
      if (!mounted) return;
      setState(() {
        _packages = options;
        _loadingOptions = false;
        _optionsFailed = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(_restoreFromDraft);
        _syncDraft();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingOptions = false);
      final retry = await showApiMessageModal(context, error);
      if (!mounted) return;
      if (retry) {
        await _loadProducts();
        return;
      }
      setState(() => _optionsFailed = true);
    }
  }

  void _goBack() {
    if (_step > 1) {
      setState(() => _step -= 1);
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _continue() async {
    if (_step == 1) {
      if (_matchedProduct == null) return;
      setState(() => _step = 2);
      return;
    }
    if (_step == 2) {
      final valid = _formKey.currentState?.validate() ?? false;
      if (!valid || _locationBlocksContinue) {
        setState(
          () => _customerAutovalidate = AutovalidateMode.onUserInteraction,
        );
        _locationFieldKey.currentState?.validate();
        return;
      }
      if (!_hasResolvedLocation) {
        _clearLocationSelection();
      }
      final quantity = int.tryParse(_quantityController.text.trim());
      if (quantity == null || quantity < 1 || quantity > 20) return;
      ref.read(installationRequestDraftProvider.notifier)
        ..setFullName(_nameController.text)
        ..setPhone(_phoneController.text)
        ..setAddress(_addressController.text)
        ..setNote(_noteController.text)
        ..setQuantity(quantity);
      setState(() => _step = 3);
      return;
    }
    if (!_hasResolvedLocation) {
      _clearLocationSelection();
    }
    final request = ref.read(installationRequestDraftProvider).toRequest();
    try {
      final saved = await LoadingHelper.runWithLoading(
        () => ref
            .read(installationApplicationControllerProvider.notifier)
            .saveRequest(request),
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(saved);
    } catch (error) {
      if (!mounted) return;
      final handledInline = handleApiError(
        error,
        fields: {
          'name': _nameFieldKey,
          'full_name': _nameFieldKey,
          'contact_name': _nameFieldKey,
          'phone': _phoneFieldKey,
          'contact_phone': _phoneFieldKey,
          'address': _addressFieldKey,
          'note': _noteFieldKey,
        },
      );
      if (handledInline) {
        setState(() {
          _step = 2;
          _customerAutovalidate = AutovalidateMode.onUserInteraction;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _nameFieldKey.currentState?.validate();
          _phoneFieldKey.currentState?.validate();
          _addressFieldKey.currentState?.validate();
          _noteFieldKey.currentState?.validate();
        });
      } else if (await showApiErrorModal(context, error) && mounted) {
        await _continue();
      }
    }
  }

  void _setLocationLabel(String value) {
    _locationController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _rememberFix({
    required LatLng location,
    required InstallationLocationSource source,
    required String locationLabel,
    double? accuracyMeters,
    DateTime? capturedAt,
  }) {
    ref.read(installationRequestDraftProvider.notifier).setLocation(
          latitude: location.latitude,
          longitude: location.longitude,
          source: source,
          locationLabel: locationLabel,
          accuracyMeters: accuracyMeters,
          capturedAt: capturedAt,
        );
  }

  void _applyPickedLocation(
    LatLng location, {
    required InstallationLocationSource source,
    double? accuracyMeters,
    DateTime? capturedAt,
  }) {
    setState(() {
      _locationSource = source;
      _selectedLocation = location;
      _resolvingLocationName = true;
      _locationError = null;
      _locationFailure = null;
      _locationNameWarning = null;
      _accuracyMeters = accuracyMeters;
      _capturedAt = capturedAt;
    });
    _setLocationLabel('');
    _rememberFix(
      location: location,
      source: source,
      locationLabel: '',
      accuracyMeters: accuracyMeters,
      capturedAt: capturedAt,
    );
    unawaited(_resolveLocationName(location));
  }

  Future<void> _resolveLocationName(LatLng location) async {
    final requestId = ++_locationNameRequestId;
    final locationName = await ref
        .read(installationApplicationRepositoryProvider)
        .reverseGeocode(
          latitude: location.latitude,
          longitude: location.longitude,
        );
    if (!mounted || requestId != _locationNameRequestId) return;
    final label = locationName?.trim() ?? '';
    final missing = label.isEmpty;
    _setLocationLabel(missing ? '' : label);
    setState(() {
      _resolvingLocationName = false;
      _locationNameWarning = missing
          ? 'installationApplication.location_name_unavailable'.tr()
          : null;
    });
    final source = _locationSource;
    if (source == null || _selectedLocation == null) return;
    _rememberFix(
      location: _selectedLocation!,
      source: source,
      locationLabel: missing ? '' : label,
      accuracyMeters: _accuracyMeters,
      capturedAt: _capturedAt,
    );
  }

  Future<void> _selectCurrentLocation() async {
    if (_loadingLocation) return;
    setState(() {
      _locationSource = InstallationLocationSource.current;
      _loadingLocation = true;
      _resolvingLocationName = false;
      _locationError = null;
      _locationFailure = null;
      _locationNameWarning = null;
    });
    _setLocationLabel('');
    ref.read(installationRequestDraftProvider.notifier)
      ..setLocationSource(InstallationLocationSource.current)
      ..clearLocation();

    try {
      final fix = await readCurrentLocation();
      if (!mounted) return;
      _applyPickedLocation(
        LatLng(fix.latitude, fix.longitude),
        source: InstallationLocationSource.current,
        accuracyMeters: fix.accuracyMeters,
        capturedAt: fix.capturedAt,
      );
    } on InstallationLocationException catch (error) {
      if (!mounted) return;
      if (error.failure == InstallationLocationFailure.serviceDisabled) {
        await _openLocationSettings();
        return;
      }
      setState(() {
        _selectedLocation = null;
        _accuracyMeters = null;
        _capturedAt = null;
        _locationFailure = error.failure;
        _locationError = installationLocationFailureMessage(error.failure);
        _customerAutovalidate = AutovalidateMode.onUserInteraction;
      });
      _setLocationLabel('');
      _locationFieldKey.currentState?.validate();
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  Future<void> _openAppSettings() async {
    _recoverLocationOnResume = true;
    await Geolocator.openAppSettings();
  }

  Future<void> _openLocationSettings() async {
    _recoverLocationOnResume = true;
    await Geolocator.openLocationSettings();
  }

  Future<void> _selectCustomLocation() async {
    final wasCustom = _locationSource == InstallationLocationSource.custom;
    setState(() {
      _locationSource = InstallationLocationSource.custom;
      _locationError = null;
      _locationFailure = null;
      _recoverLocationOnResume = false;
      if (!wasCustom) {
        _selectedLocation = null;
        _accuracyMeters = null;
        _capturedAt = null;
        _locationNameWarning = null;
        _setLocationLabel('');
      }
    });
    final draft = ref.read(installationRequestDraftProvider.notifier)
      ..setLocationSource(InstallationLocationSource.custom);
    if (!wasCustom) draft.clearLocation();
    await _openCustomPicker();
  }

  Future<void> _openCustomPicker() async {
    final picked = await AppNavigation.pushRoute<InstallationMapPick>(
      context,
      SlidePageRoute(
        builder: (_) => InstallationLocationPickerPage(
          initialLatitude: _locationSource == InstallationLocationSource.custom
              ? _selectedLocation?.latitude
              : null,
          initialLongitude: _locationSource == InstallationLocationSource.custom
              ? _selectedLocation?.longitude
              : null,
        ),
      ),
      target: 'installation-location-picker',
    );
    if (!mounted || picked == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyPickedLocation(
        LatLng(picked.latitude, picked.longitude),
        source: InstallationLocationSource.custom,
        accuracyMeters: picked.accuracyMeters,
        capturedAt: picked.capturedAt,
      );
    });
  }

  void _onLocationFieldTap() {
    if (_locationSource == InstallationLocationSource.custom) {
      unawaited(_openCustomPicker());
      return;
    }
    unawaited(_selectCurrentLocation());
  }

  String _requiredMessage(String fieldKey) {
    return 'requests.required_field'.tr(namedArgs: {'field': fieldKey.tr()});
  }

  String? _translateError(String? key, {String? fieldKey}) {
    if (key == null) return null;
    if (key == 'requests.required' && fieldKey != null) {
      return _requiredMessage(fieldKey);
    }
    if (key == 'requests.max_length') {
      return 'requests.max_length'.tr(namedArgs: {'max': '30'});
    }
    return key.tr();
  }

  String? _addressError(String? value) {
    final key = installationAddressError(value);
    if (key == null) return null;
    if (key == 'requests.required') {
      return _requiredMessage('requests.address');
    }
    if (key == 'requests.max_length') {
      return 'requests.max_length'.tr(namedArgs: {'max': '255'});
    }
    return key.tr();
  }

  String? _quantityError(String? value) {
    final quantity = int.tryParse(value?.trim() ?? '');
    if (quantity == null || quantity < 1) {
      return 'installationApplication.quantity_min_error'.tr();
    }
    if (quantity > 20) {
      return 'installationApplication.quantity_max_error'.tr();
    }
    return null;
  }

  String? _noteError(String? value) {
    final key = installationNoteError(value);
    if (key == null) return null;
    return 'requests.max_length'.tr(namedArgs: {'max': '255'});
  }

  String _serviceLabel(String type) {
    if (type == 'CG') return 'installationApplication.cg_router'.tr();
    return 'FTTH';
  }

  String _points(double amount) {
    return '${NumberFormat('#,##0.0', 'en').format(amount)} ${'topup.pts'.tr()}';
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
    final isEditing = ref.watch(
      installationRequestDraftProvider.select((draft) => draft.isEditing),
    );
    final barTitle = isEditing
        ? 'installationApplication.edit_request'.tr()
        : 'installationApplication.new_request'.tr();
    final product = _matchedProduct;
    final submitting =
        ref.watch(installationApplicationControllerProvider).isSubmitting;
    final title = switch (_step) {
      1 => 'installationApplication.plan_title'.tr(),
      2 => 'installationApplication.customer_info_title'.tr(),
      _ => 'installationApplication.review_title'.tr(),
    };
    final description = switch (_step) {
      1 => 'installationApplication.plan_desc'.tr(),
      2 => 'installationApplication.customer_info_desc'.tr(),
      _ => 'installationApplication.review_desc'.tr(),
    };

    return PopScope(
      canPop: _step <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _step <= 1) return;
        setState(() => _step -= 1);
      },
      child: InstallationWizardScaffold(
        step: _step,
        barTitle: barTitle,
        title: title,
        description: description,
        actionLabel: _step == 3 ? 'common.submit'.tr() : 'common.continue'.tr(),
        actionEnabled: switch (_step) {
          1 => !_loadingOptions && product != null,
          2 => !_locationBlocksContinue,
          _ => !submitting && !_locationBlocksContinue,
        },
        onAction: _continue,
        onBack: _goBack,
        onStepSelected: (step) {
          if (step < _step) setState(() => _step = step);
        },
        child: switch (_step) {
          1 => _buildPackageStep(product),
          2 => _buildCustomerStep(),
          _ => _buildReviewStep(product),
        },
      ),
    );
  }

  Widget _buildPackageStep(InstallationApplicationOption? product) {
    final providers = availableProviderLines(_packages);
    final speeds = _productLine == null
        ? const <int>[]
        : availableSpeeds(_packages, _productLine!);
    final cycles = _productLine == null || _speedMbps == null
        ? const <int>[]
        : availableCycles(
            _packages,
            _productLine!,
            _speedMbps!,
          );

    return AppCard(
      elevated: false,
      bordered: false,
      borderRadius: AppStyle.borderRadiusListCard,
      padding: const EdgeInsets.fromLTRB(
        AppStyle.spaceLg,
        AppStyle.spaceLg,
        AppStyle.spaceLg,
        AppStyle.spaceXl,
      ),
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
            _EmptyCatalog(
              message: 'installationApplication.options_unavailable'.tr(),
              onRetry: _loadProducts,
            )
          else ...[
            const SizedBox(height: AppStyle.spaceXl),
            _SectionLabel(
              label: 'installationApplication.network_provider'.tr(),
            ),
            const SizedBox(height: AppStyle.spaceSm),
            if (providers.isEmpty)
              Text(
                'installationApplication.no_matching_packages'.tr(),
                style: AppTheme.body(color: AppColors.textMuted),
              )
            else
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
            else if (speeds.isEmpty)
              Text(
                'installationApplication.no_matching_packages'.tr(),
                style: AppTheme.body(color: AppColors.textMuted),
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
            else if (cycles.isEmpty)
              Text(
                'installationApplication.no_matching_packages'.tr(),
                style: AppTheme.body(color: AppColors.textMuted),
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
                        onTap: () => _selectCycle(cycle),
                      ),
                    )
                    .toList(),
              ),
            if (_monthCycle != null && product != null) ...[
              const SizedBox(height: AppStyle.spaceXl),
              _SectionLabel(
                label: 'installationApplication.selected_package'.tr(),
              ),
              const SizedBox(height: AppStyle.spaceSm),
              _SelectedPackageSummary(
                provider: product.lineLabelFor(context.locale.languageCode),
                speed: 'installationApplication.speed_mbps'.tr(
                  namedArgs: {
                    'speed': '${productSpeedMbps(product)}',
                  },
                ),
                month: _periodLabel(product.monthCycle, product.monthCycleUnit),
                price: _points(product.productPrice),
                installationFee: _points(product.installationFee),
                total: _points(product.totalInitialPayment),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildLocationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel(
          label: 'installationApplication.installation_location'.tr(),
        ),
        const SizedBox(height: AppStyle.spaceSm),
        AppChoiceGrid(
          children: [
            _LocationSourceOption(
              label: 'installationApplication.current_location'.tr(),
              selected: _locationSource == InstallationLocationSource.current,
              onTap: _selectCurrentLocation,
            ),
            _LocationSourceOption(
              label: 'installationApplication.custom_location'.tr(),
              selected: _locationSource == InstallationLocationSource.custom,
              onTap: _selectCustomLocation,
            ),
          ],
        ),
        const SizedBox(height: AppStyle.spaceLg),
        AppInput(
          controller: _locationController,
          formFieldKey: _locationFieldKey,
          label: 'installationApplication.location_description'.tr(),
          hint: 'installationApplication.location_hint'.tr(),
          prefixIcon: LucideIcons.map_pin,
          keyboardType: TextInputType.none,
          maxLines: 2,
          maxLength: 255,
          readOnly: true,
          fillColor: AppColors.primarySoft,
          onTap: _onLocationFieldTap,
          validator: _locationFieldError,
        ),
        if (_locationNameWarning != null) ...[
          const SizedBox(height: 6),
          Text(
            _locationNameWarning!,
            style: AppTheme.caption(color: AppColors.textMuted),
          ),
        ],
        if (_locationFailure ==
            InstallationLocationFailure.permissionDeniedForever)
          _locationAction(
            'installationApplication.location_open_app_settings'.tr(),
            _openAppSettings,
          ),
        if (_locationFailure == InstallationLocationFailure.timeout ||
            _accuracyBlocksSubmit)
          _locationAction(
            'installationApplication.location_retry'.tr(),
            _selectCurrentLocation,
          ),
      ],
    );
  }

  Widget _locationAction(String label, Future<void> Function() onPressed) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: _loadingLocation ? null : () => unawaited(onPressed()),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 0),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: AppColors.primary,
        ),
        child: Text(label),
      ),
    );
  }

  Widget _buildCustomerStep() {
    return AppCard(
      elevated: false,
      bordered: false,
      borderRadius: AppStyle.borderRadiusListCard,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Form(
        key: _formKey,
        autovalidateMode: _customerAutovalidate,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppInput(
              controller: _nameController,
              formFieldKey: _nameFieldKey,
              label: '${'requests.contact_name'.tr()} *',
              hint: 'requests.contact_name_hint'.tr(),
              prefixIcon: LucideIcons.user,
              textInputAction: TextInputAction.next,
              maxLength: 30,
              inputFormatters: [maxLengthLimiter(30)],
              validator: (value) =>
                  _translateError(
                    installationFullNameError(value),
                    fieldKey: 'requests.contact_name',
                  ) ??
                  apiFieldError('name') ??
                  apiFieldError('full_name') ??
                  apiFieldError('contact_name'),
              onChanged: (value) {
                clearApiFieldError('name', key: _nameFieldKey);
                clearApiFieldError('full_name', key: _nameFieldKey);
                clearApiFieldError('contact_name', key: _nameFieldKey);
                ref
                    .read(installationRequestDraftProvider.notifier)
                    .setFullName(value);
              },
            ),
            const SizedBox(height: AppStyle.spaceXs),
            AppInput(
              controller: _phoneController,
              formFieldKey: _phoneFieldKey,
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
              validator: (value) =>
                  _translateError(installationPhoneError(value)) ??
                  apiFieldError('phone') ??
                  apiFieldError('contact_phone'),
              onChanged: (value) {
                clearApiFieldError('phone', key: _phoneFieldKey);
                clearApiFieldError('contact_phone', key: _phoneFieldKey);
                _phoneFieldKey.currentState?.validate();
                ref
                    .read(installationRequestDraftProvider.notifier)
                    .setPhone(value);
              },
            ),
            const SizedBox(height: AppStyle.spaceXs),
            AppInput(
              controller: _quantityController,
              label: '${'installationApplication.quantity'.tr()} *',
              hint: 'installationApplication.quantity_hint'.tr(),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              maxLength: 2,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                maxLengthLimiter(2),
              ],
              validator: _quantityError,
              onChanged: (_) {
                setState(() {});
                final quantity = int.tryParse(_quantityController.text.trim());
                if (quantity != null && quantity >= 1 && quantity <= 20) {
                  ref
                      .read(installationRequestDraftProvider.notifier)
                      .setQuantity(quantity);
                }
              },
            ),
            const SizedBox(height: AppStyle.spaceXs),
            AppInput(
              controller: _addressController,
              formFieldKey: _addressFieldKey,
              label: '${'requests.address'.tr()} *',
              hint: 'requests.address_hint'.tr(),
              prefixIcon: LucideIcons.map_pin,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.next,
              maxLines: 2,
              maxLength: 255,
              inputFormatters: [maxLengthLimiter(255)],
              validator: (value) =>
                  _addressError(value) ?? apiFieldError('address'),
              onChanged: (value) {
                clearApiFieldError('address', key: _addressFieldKey);
                ref
                    .read(installationRequestDraftProvider.notifier)
                    .setAddress(value);
              },
            ),
            const SizedBox(height: AppStyle.spaceXs),
            _buildLocationSection(),
            const SizedBox(height: AppStyle.spaceXs),
            AppInput(
              controller: _noteController,
              formFieldKey: _noteFieldKey,
              label: 'requests.note'.tr(),
              hint: 'requests.note_hint'.tr(),
              prefixIcon: LucideIcons.notebook_pen,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              maxLines: 2,
              maxLength: 255,
              inputFormatters: [maxLengthLimiter(255)],
              validator: (value) => _noteError(value) ?? apiFieldError('note'),
              onChanged: (value) {
                clearApiFieldError('note', key: _noteFieldKey);
                ref
                    .read(installationRequestDraftProvider.notifier)
                    .setNote(value);
              },
            ),
            const SizedBox(height: AppStyle.spaceXs),
            AppPhotoPicker(
              selectedPhotos: _selectedPhotos,
              maxPhotos: 1,
              showCounter: false,
              label: 'requests.upload_photo'.tr(),
              onPickImage: _pickInstallationPhoto,
              onRemovePhoto: _removeInstallationPhoto,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewStep(InstallationApplicationOption? product) {
    final draft = ref.watch(installationRequestDraftProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReviewGroup(
          icon: LucideIcons.package,
          title: 'installationApplication.step_package'.tr(),
          children: [
            _ReviewRow(
              label: 'requests.ticket_number'.tr(),
              value: draft.ticketNumber ?? '',
            ),
            _ReviewRow(
              label: 'installationApplication.service_type'.tr(),
              value: _serviceLabel(draft.serviceType),
            ),
            if (product != null) ...[
              _ReviewRow(
                label: 'installationApplication.network_provider'.tr(),
                value: product.lineLabelFor(context.locale.languageCode),
              ),
              _ReviewRow(
                label: 'installationApplication.internet_speed'.tr(),
                value: 'installationApplication.speed_mbps'.tr(
                  namedArgs: {'speed': '${productSpeedMbps(product)}'},
                ),
              ),
              _ReviewRow(
                label: 'installationApplication.billing_period'.tr(),
                value: _periodLabel(
                  product.monthCycle,
                  product.monthCycleUnit,
                ),
              ),
              _ReviewRow(
                label: 'requests.package_price'.tr(),
                value: _points(product.productPrice),
              ),
              _ReviewRow(
                label: 'installationApplication.installation_fee'.tr(),
                value: _points(product.installationFee),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        _ReviewGroup(
          icon: LucideIcons.user,
          title: 'installationApplication.step_customer'.tr(),
          children: [
            _ReviewRow(
              label: 'requests.contact_name'.tr(),
              value: draft.fullName,
            ),
            _ReviewRow(
              label: 'requests.phone'.tr(),
              value: draft.phone,
            ),
            _ReviewRow(
              label: 'requests.address'.tr(),
              value: draft.address,
            ),
            if (draft.locationSource != null)
              _ReviewRow(
                label: 'installationApplication.installation_location'.tr(),
                value:
                    draft.locationSource == InstallationLocationSource.current
                        ? 'installationApplication.current_location'.tr()
                        : 'installationApplication.custom_location'.tr(),
              ),
            _ReviewRow(
              label: 'installationApplication.location_description'.tr(),
              value: installationLocationLabelForSubmit(draft.locationLabel) ??
                  (draft.latitude == null
                      ? ''
                      : 'installationApplication.location_name_unavailable'
                          .tr()),
            ),
            if (draft.locationSource == InstallationLocationSource.current &&
                draft.accuracyMeters != null)
              _ReviewRow(
                label: 'installationApplication.location_accuracy'.tr(),
                value:
                    switch (installationAccuracyBand(draft.accuracyMeters!)) {
                  InstallationAccuracyBand.good =>
                    'installationApplication.location_accuracy_good',
                  InstallationAccuracyBand.warning =>
                    'installationApplication.location_accuracy_warning',
                  InstallationAccuracyBand.retry =>
                    'installationApplication.location_accuracy_retry',
                }
                        .tr(
                  namedArgs: {
                    'meters': draft.accuracyMeters!.round().toString(),
                  },
                ),
              ),
            _ReviewRow(
              label: 'installationApplication.quantity'.tr(),
              value: '${draft.quantity}',
            ),
            _ReviewRow(
              label: 'requests.note'.tr(),
              value: draft.note ?? '',
            ),
          ],
        ),
      ],
    );
  }
}

class _ReviewGroup extends StatelessWidget {
  const _ReviewGroup({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: false,
      bordered: false,
      borderRadius: AppStyle.borderRadiusListCard,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: AppColors.primary),
              ),
              const SizedBox(width: 8),
              Text(title, style: AppTheme.body(weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                weight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppTheme.body(color: AppColors.textMuted),
        ),
        const SizedBox(height: 8),
        OfflineRetryButton(onPressed: onRetry),
      ],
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
        Expanded(
          child: Text(
            label,
            softWrap: true,
            style:
                AppTheme.body(weight: FontWeight.w700).copyWith(fontSize: 13),
          ),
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
    required this.month,
    required this.installationFee,
    this.total,
  });

  final String provider;
  final String speed;
  final String month;
  final String price;
  final String installationFee;
  final String? total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PriceLine(
            label: 'installationApplication.network_provider'.tr(),
            value: provider,
          ),
          const SizedBox(height: 8),
          _PriceLine(
            label: 'installationApplication.internet_speed'.tr(),
            value: speed,
          ),
          const SizedBox(height: 8),
          _PriceLine(
            label: 'installationApplication.billing_period'.tr(),
            value: month,
          ),
          const SizedBox(height: 8),
          _PriceLine(
            label: 'requests.package_price'.tr(),
            value: price,
          ),
          const SizedBox(height: 8),
          _PriceLine(
            label: 'installationApplication.installation_fee'.tr(),
            value: installationFee,
          ),
          if (total != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1),
            ),
            _PriceLine(
              label: 'installationApplication.total_initial'.tr(),
              value: total!,
              emphasize: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasize
                ? AppTheme.body(weight: FontWeight.w700)
                : AppTheme.caption(),
          ),
        ),
        Text(
          value,
          style: AppTheme.body(
            weight: FontWeight.w500,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}

class _LocationSourceOption extends StatelessWidget {
  const _LocationSourceOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                width: 16,
                height: 16,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.paperBorder,
                    width: 1,
                  ),
                ),
                child: selected
                    ? const Icon(
                        LucideIcons.check,
                        size: 10,
                        color: AppColors.onPrimary,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body(
                    weight: selected ? FontWeight.w700 : FontWeight.w500,
                    color:
                        selected ? AppColors.primary : AppColors.textSecondary,
                  ).copyWith(
                    fontSize: 13,
                    height: AppTheme.lineHeightMyanmarSafe,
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
