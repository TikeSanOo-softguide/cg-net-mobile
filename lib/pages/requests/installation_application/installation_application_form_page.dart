import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_card/app_card.dart';
import '../../../components/offline_notice_bar/offline_notice_bar.dart';
import '../../../components/app_spinner/app_spinner.dart';
import '../../../components/app_choice_chip/app_choice_chip.dart';
import '../../../components/app_input/app_input.dart';
import '../../../components/app_select/app_select_dropdown.dart';
import '../../../core/network/api_message_modal.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../core/utils/api_field_error.dart';
import '../../../core/utils/loading_helper.dart';
import '../../../core/utils/location_name.dart';
import '../../../core/utils/max_length_limiter.dart';
import '../../../models/requests/installation_application/installation_application_model.dart';
import 'installation_application_controller.dart';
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
    with ApiFieldErrorsMixin<InstallationApplicationFormPage> {
  static final Map<String, String> _nominatimCache = {};
  static DateTime? _lastNominatimRequestAt;

  final _nameFieldKey = GlobalKey<FormFieldState<String>>();
  final _phoneFieldKey = GlobalKey<FormFieldState<String>>();
  final _addressFieldKey = GlobalKey<FormFieldState<String>>();
  final _noteFieldKey = GlobalKey<FormFieldState<String>>();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _noteController;
  late final TextEditingController _quantityController;
  late final Dio _nominatimDio = Dio(
    BaseOptions(
      baseUrl: 'https://nominatim.openstreetmap.org',
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 8),
      headers: const {
        'User-Agent': 'YNO-CG-NET-Mobile/1.0.0 (com.cgnet.cg_net_mobile)',
      },
    ),
  );
  int _step = 1;
  List<InstallationApplicationOption> _packages = const [];
  bool _loadingOptions = true;
  bool _optionsFailed = false;
  String _serviceType = 'FTTH';
  String? _productLine;
  int? _speedMbps;
  int? _monthCycle;
  AutovalidateMode _customerAutovalidate = AutovalidateMode.disabled;
  final MapController _mapController = MapController();
  LatLng? _selectedLocation;
  String? _selectedLocationName;
  bool _resolvingLocationName = false;
  int _locationNameRequestId = 0;
  bool _loadingLocation = false;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(installationRequestDraftProvider);
    _nameController = TextEditingController(text: draft.fullName);
    _phoneController = TextEditingController(text: draft.phone);
    _addressController = TextEditingController(text: draft.address);
    _noteController = TextEditingController(text: draft.note ?? '');
    _quantityController = TextEditingController(
      text: widget.initialQuantity?.toString() ?? '',
    );
    if (draft.latitude != null && draft.longitude != null) {
      _selectedLocation = LatLng(draft.latitude!, draft.longitude!);
      _resolvingLocationName = true;
      final location = _selectedLocation!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_resolveLocationName(location));
      });
    }
    Future.microtask(() {
      _loadProducts();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _noteController.dispose();
    _quantityController.dispose();
    _nominatimDio.close(force: true);
    _mapController.dispose();
    super.dispose();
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
      if (!valid || _selectedLocation == null) {
        setState(
          () {
            _customerAutovalidate = AutovalidateMode.onUserInteraction;
            if (_selectedLocation == null) {
              _locationError = 'installationApplication.location_required'.tr();
            }
          },
        );
        return;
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

  void _selectLocation(LatLng location) {
    setState(() {
      _selectedLocation = location;
      _selectedLocationName = null;
      _resolvingLocationName = true;
      _locationError = null;
    });
    ref.read(installationRequestDraftProvider.notifier).setLocation(
          location.latitude,
          location.longitude,
        );
    unawaited(_resolveLocationName(location));
  }

  Future<void> _resolveLocationName(LatLng location) async {
    final requestId = ++_locationNameRequestId;
    String? locationName;
    try {
      final placemarks = await Geocoding().placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );
      locationName = nearestLocationName(placemarks);
    } on PlatformException catch (error) {
      debugPrint(
        '[location] Native reverse geocoding failed (${error.code})',
      );
    } on Exception catch (error) {
      debugPrint(
        '[location] Native reverse geocoding failed (${error.runtimeType})',
      );
    }

    if (!mounted || requestId != _locationNameRequestId) return;
    if (locationName == null) {
      try {
        locationName = await _resolveWithNominatim(location, requestId);
      } on DioException catch (error) {
        debugPrint(
          '[location] Nominatim reverse geocoding failed '
          '(${error.type}, status: ${error.response?.statusCode})',
        );
      }
    }

    if (!mounted || requestId != _locationNameRequestId) return;
    setState(() {
      _selectedLocationName = locationName;
      _resolvingLocationName = false;
    });
  }

  Future<String?> _resolveWithNominatim(
    LatLng location,
    int requestId,
  ) async {
    final cacheKey = '${location.latitude.toStringAsFixed(5)},'
        '${location.longitude.toStringAsFixed(5)}';
    final cachedName = _nominatimCache[cacheKey];
    if (cachedName != null) return cachedName;

    final lastRequestAt = _lastNominatimRequestAt;
    if (lastRequestAt != null) {
      final remaining =
          const Duration(seconds: 1) - DateTime.now().difference(lastRequestAt);
      if (remaining > Duration.zero) await Future<void>.delayed(remaining);
    }
    if (!mounted || requestId != _locationNameRequestId) return null;

    _lastNominatimRequestAt = DateTime.now();
    final response = await _nominatimDio.get<Map<String, dynamic>>(
      '/reverse',
      queryParameters: {
        'format': 'jsonv2',
        'lat': location.latitude,
        'lon': location.longitude,
        'zoom': 18,
        'addressdetails': 1,
      },
      options: Options(headers: const {'Accept-Language': 'en'}),
    );
    final locationName = _formatNominatimLocationName(response.data);
    if (locationName != null) _nominatimCache[cacheKey] = locationName;
    return locationName;
  }

  String? _formatNominatimLocationName(Map<String, dynamic>? result) {
    if (result == null) return null;
    final rawAddress = result['address'];
    if (rawAddress is Map) {
      String? firstAddressValue(List<String> keys) {
        for (final key in keys) {
          final value = rawAddress[key];
          if (value is String && value.trim().isNotEmpty) {
            return value.trim();
          }
        }
        return null;
      }

      final street = [
        firstAddressValue(['house_number']),
        firstAddressValue(['road', 'pedestrian', 'residential']),
      ].whereType<String>().join(' ');
      final area = firstAddressValue([
        'neighbourhood',
        'suburb',
        'quarter',
        'city_district',
      ]);
      final city = firstAddressValue([
        'city',
        'town',
        'village',
        'municipality',
        'hamlet',
      ]);
      final parts = <String?>[
        if (street.isNotEmpty) street,
        if (area != null) area,
        if (city != null) city,
        if (city == null) firstAddressValue(['state']),
      ].whereType<String>().toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }

    final displayName = result['display_name'];
    return displayName is String && displayName.trim().isNotEmpty
        ? displayName.trim()
        : null;
  }

  Future<void> _useCurrentLocation() async {
    if (_loadingLocation) return;
    setState(() {
      _loadingLocation = true;
      _locationError = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception(
          'installationApplication.location_service_disabled'.tr(),
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(
          'installationApplication.location_permission_denied'.tr(),
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      final location = LatLng(position.latitude, position.longitude);
      _selectLocation(location);
      _mapController.move(location, 16);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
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
          2 => true,
          _ => !submitting,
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
                        label: line,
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
                provider: providerLineOf(product),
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

  Widget _buildLocationMap() {
    final center = _selectedLocation ?? const LatLng(16.8661, 96.1951);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionLabel(
          label: '${'installationApplication.installation_location'.tr()} *',
        ),
        const SizedBox(height: AppStyle.spaceSm),
        ClipRRect(
          borderRadius: AppStyle.borderRadiusMd,
          child: SizedBox(
            height: 220,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: _selectedLocation == null ? 11 : 16,
                    onTap: (_, location) => _selectLocation(location),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.cgnet.cg_net_mobile',
                    ),
                    if (_selectedLocation != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedLocation!,
                            width: 44,
                            height: 44,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_pin,
                              size: 44,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    SimpleAttributionLayer.singleLink(
                      text: '',
                      alignment: Alignment.bottomLeft,
                      textStyle: const TextStyle(fontSize: 10),
                      backgroundColor: Colors.white.withValues(alpha: 0.72),
                      onTap: () async {
                        await launchUrl(
                          Uri.parse('https://www.openstreetmap.org/copyright'),
                        );
                      },
                    ),
                  ],
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: IconButton(
                    onPressed: _loadingLocation ? null : _useCurrentLocation,
                    icon: _loadingLocation
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.locate_fixed),
                    tooltip:
                        'installationApplication.use_current_location'.tr(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Theme.of(context).primaryColor,
                      fixedSize: const Size(44, 44),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_selectedLocation != null) ...[
          const SizedBox(height: AppStyle.spaceSm),
          SizedBox(
            height: 36,
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                _resolvingLocationName
                    ? 'installationApplication.location_name_loading'.tr()
                    : _selectedLocationName == null
                        ? 'installationApplication.location_name_unavailable'
                            .tr()
                        : 'installationApplication.location_near'.tr(
                            namedArgs: {'address': _selectedLocationName!},
                          ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.caption(),
              ),
            ),
          ),
        ],
        if (_locationError != null) ...[
          const SizedBox(height: AppStyle.spaceXs),
          Text(
            _locationError!,
            style: AppTheme.fieldError(),
          ),
        ],
      ],
    );
  }

  Widget _buildCustomerStep() {
    return AppCard(
      elevated: false,
      bordered: false,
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
            _buildLocationMap(),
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
                value: providerLineOf(product),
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
            if (draft.latitude != null)
              _ReviewRow(
                label: 'installationApplication.latitude'.tr(),
                value: draft.latitude!.toStringAsFixed(6),
              ),
            if (draft.longitude != null)
              _ReviewRow(
                label: 'installationApplication.longitude'.tr(),
                value: draft.longitude!.toStringAsFixed(6),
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
