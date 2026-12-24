import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../components/app_choice_chip/app_choice_chip.dart';
import '../../../components/app_input/app_input.dart';
import '../../../core/router/app_navigation.dart';
import '../../../core/router/slide_page.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';
import '../../../data/requests/installation_application/installation_application_repository.dart';
import '../installation_application/installation_current_location.dart';
import '../installation_application/installation_location_picker_page.dart';
import '../installation_application/installation_request_draft.dart';

class RelocationLocationValue {
  const RelocationLocationValue({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.accuracyMeters,
    this.capturedAt,
    this.description,
  });

  final double latitude;
  final double longitude;
  final InstallationLocationSource source;
  final double? accuracyMeters;
  final DateTime? capturedAt;
  final String? description;
}

/// Optional map/GPS picker for the relocation new address.
class RelocationLocationFields extends ConsumerStatefulWidget {
  const RelocationLocationFields({
    super.key,
    this.initial,
    required this.onChanged,
    this.onBlocksSubmitChanged,
  });

  final RelocationLocationValue? initial;
  final ValueChanged<RelocationLocationValue?> onChanged;

  /// True while GPS/name is loading or accuracy must be retried (like installation).
  final ValueChanged<bool>? onBlocksSubmitChanged;

  @override
  ConsumerState<RelocationLocationFields> createState() =>
      _RelocationLocationFieldsState();
}

class _RelocationLocationFieldsState
    extends ConsumerState<RelocationLocationFields> with WidgetsBindingObserver {
  final _locationFieldKey = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _locationController;

  InstallationLocationSource? _locationSource;
  LatLng? _selectedLocation;
  double? _accuracyMeters;
  DateTime? _capturedAt;
  String? _locationError;
  String? _locationNameWarning;
  InstallationLocationFailure? _locationFailure;
  bool _loadingLocation = false;
  bool _resolvingLocationName = false;
  bool _recoverLocationOnResume = false;
  int _locationNameRequestId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initial = widget.initial;
    _locationSource = initial == null
        ? null
        : (initial.source == InstallationLocationSource.custom
            ? InstallationLocationSource.custom
            : InstallationLocationSource.current);
    _selectedLocation = initial == null
        ? null
        : LatLng(initial.latitude, initial.longitude);
    _accuracyMeters = initial?.accuracyMeters;
    _capturedAt = initial?.capturedAt;
    final label = installationLocationLabelForSubmit(initial?.description ?? '');
    _locationController = TextEditingController(text: label ?? '');
    if (_selectedLocation != null && (label == null || label.isEmpty)) {
      _resolvingLocationName = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_resolveLocationName(_selectedLocation!));
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncBlocksSubmit();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

  /// Optional location: empty is fine. Block only while incomplete/loading.
  bool get _locationBlocksSubmit {
    if (!_hasLocationInput) return false;
    if (_accuracyBlocksSubmit) return true;
    if (_loadingLocation || _resolvingLocationName) return true;
    return false;
  }

  void _syncBlocksSubmit() {
    widget.onBlocksSubmitChanged?.call(_locationBlocksSubmit);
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
    if (!_hasLocationInput) return null;
    if (_loadingLocation || _resolvingLocationName) return null;
    if (_selectedLocation == null) {
      return 'installationApplication.location_required'.tr();
    }
    return null;
  }

  void _notifyParent() {
    final location = _selectedLocation;
    final source = _locationSource;
    if (location == null || source == null || _accuracyBlocksSubmit) {
      widget.onChanged(null);
      _syncBlocksSubmit();
      return;
    }
    widget.onChanged(
      RelocationLocationValue(
        latitude: roundInstallationCoordinate(location.latitude),
        longitude: roundInstallationCoordinate(location.longitude),
        source: source,
        accuracyMeters: _accuracyMeters == null
            ? null
            : roundInstallationAccuracy(_accuracyMeters!),
        capturedAt: _capturedAt,
        description:
            installationLocationLabelForSubmit(_locationController.text),
      ),
    );
    _syncBlocksSubmit();
  }

  void _setLocationLabel(String value) {
    _locationController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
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
      _accuracyMeters = accuracyMeters;
      _capturedAt = capturedAt;
      _locationError = null;
      _locationFailure = null;
      _locationNameWarning = null;
      _resolvingLocationName = true;
    });
    _setLocationLabel('');
    _notifyParent();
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
    _notifyParent();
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
      _selectedLocation = null;
      _accuracyMeters = null;
      _capturedAt = null;
    });
    _setLocationLabel('');
    widget.onChanged(null);
    _syncBlocksSubmit();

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
      });
      _setLocationLabel('');
      _locationFieldKey.currentState?.validate();
      widget.onChanged(null);
      _syncBlocksSubmit();
    } finally {
      if (mounted) {
        setState(() => _loadingLocation = false);
        _syncBlocksSubmit();
      }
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
    if (!wasCustom) {
      widget.onChanged(null);
      _syncBlocksSubmit();
    }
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
      target: 'relocation-location-picker',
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionLabel(
          labelKey: 'installationApplication.installation_location',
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
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.labelKey});

  final String labelKey;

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
            labelKey.tr(),
            softWrap: true,
            style:
                AppTheme.body(weight: FontWeight.w700).copyWith(fontSize: 13),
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
                  style: AppTheme.body(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
