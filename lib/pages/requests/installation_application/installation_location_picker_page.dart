import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_button/app_button.dart';
import 'installation_current_location.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';

class InstallationMapPick {
  const InstallationMapPick({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final DateTime? capturedAt;
}

class InstallationLocationPickerPage extends StatefulWidget {
  const InstallationLocationPickerPage({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  final double? initialLatitude;
  final double? initialLongitude;

  @override
  State<InstallationLocationPickerPage> createState() =>
      _InstallationLocationPickerPageState();
}

class _InstallationLocationPickerPageState
    extends State<InstallationLocationPickerPage> with WidgetsBindingObserver {
  static const _yangon = LatLng(16.8661, 96.1951);
  static const _streetTiles =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const _satelliteTiles =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const _roadTiles =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}';
  static const _placeTiles =
      'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';
  static const _detailZoom = 18.0;
  static const _streetZoom = 16.0;

  final MapController _mapController = MapController();
  late final LatLng _center;
  late bool _canConfirm;
  bool _satellite = false;
  bool _dragging = false;
  bool _locating = false;
  bool _closing = false;
  bool _pinMovedAfterGps = false;
  bool _recoverLocationOnResume = false;
  String? _locationError;
  InstallationLocationFailure? _locationFailure;
  InstallationGpsFix? _gpsFix;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lat = widget.initialLatitude;
    final lng = widget.initialLongitude;
    if (lat != null && lng != null) {
      _center = LatLng(lat, lng);
      _canConfirm = true;
    } else {
      _center = _yangon;
      _canConfirm = false;
    }
  }

  @override
  void dispose() {
    _closing = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
    _mapController.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_recoverLocationOnResume) {
      return;
    }
    _recoverLocationOnResume = false;
    unawaited(_goToCurrentLocation());
  }

  bool get _mapActive => mounted && !_closing;

  void _scheduleMapSetState(VoidCallback update) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_mapActive) return;
      setState(update);
    });
  }

  void _onMapEvent(MapEvent event) {
    if (!_mapActive) return;
    final ended = event is MapEventMoveEnd ||
        event is MapEventFlingAnimationEnd ||
        event is MapEventDoubleTapZoomEnd;
    if (!ended) return;
    if (!_dragging && _canConfirm) return;
    _scheduleMapSetState(() {
      _dragging = false;
      _canConfirm = true;
    });
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (!_mapActive || !hasGesture || _dragging) return;
    _dragging = true;
    _pinMovedAfterGps = true;
    _scheduleMapSetState(() {
      _canConfirm = true;
      _locationError = null;
      _locationFailure = null;
    });
  }

  Future<void> _goToCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
      _locationFailure = null;
    });
    try {
      final fix = await readCurrentLocation();
      if (!_mapActive) return;
      _gpsFix = fix;
      _pinMovedAfterGps = false;
      _mapController.move(
        LatLng(fix.latitude, fix.longitude),
        _detailZoom,
      );
      setState(() => _canConfirm = true);
    } on InstallationLocationException catch (error) {
      if (!_mapActive) return;
      if (error.failure == InstallationLocationFailure.serviceDisabled) {
        await _openLocationSettings();
        return;
      }
      setState(() {
        _locationFailure = error.failure;
        _locationError = installationLocationFailureMessage(error.failure);
      });
    } finally {
      if (_mapActive) setState(() => _locating = false);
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

  void _closeMap([InstallationMapPick? result]) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(result);
  }

  bool get _gpsAccuracyBlocksConfirm {
    final meters = _gpsFix?.accuracyMeters;
    if (meters == null || _pinMovedAfterGps) return false;
    return installationAccuracyBand(meters) == InstallationAccuracyBand.retry;
  }

  void _confirm() {
    if (!_canConfirm || _closing || _gpsAccuracyBlocksConfirm) return;
    final center = _mapController.camera.center;
    final keepGps = _gpsFix != null && !_pinMovedAfterGps;
    _closeMap(
      InstallationMapPick(
        latitude: roundInstallationCoordinate(center.latitude),
        longitude: roundInstallationCoordinate(center.longitude),
        accuracyMeters: keepGps ? _gpsFix!.accuracyMeters : null,
        capturedAt: keepGps ? _gpsFix!.capturedAt : DateTime.now().toUtc(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCurvedScaffold(
      title: Text(
        'installationApplication.select_location'.tr(),
        style: AppTheme.topBarTitle(),
      ),
      showBack: true,
      onBack: () => _closeMap(),
      body: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppStyle.radiusCurve),
              ),
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: _canConfirm ? _detailZoom : _streetZoom,
                      minZoom: 5,
                      maxZoom: 19,
                      onMapEvent: _onMapEvent,
                      onPositionChanged: _onPositionChanged,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            _satellite ? _satelliteTiles : _streetTiles,
                        userAgentPackageName: 'com.cgnet.cg_net_mobile',
                        maxZoom: 19,
                      ),
                      if (_satellite) ...[
                        TileLayer(
                          urlTemplate: _roadTiles,
                          userAgentPackageName: 'com.cgnet.cg_net_mobile',
                          maxZoom: 19,
                        ),
                        TileLayer(
                          urlTemplate: _placeTiles,
                          userAgentPackageName: 'com.cgnet.cg_net_mobile',
                          maxZoom: 19,
                        ),
                      ],
                      SimpleAttributionLayer.singleLink(
                        text: _satellite ? '© Esri' : '© OpenStreetMap',
                        alignment: Alignment.bottomLeft,
                        textStyle: const TextStyle(fontSize: 10),
                        backgroundColor: Colors.white.withValues(alpha: 0.72),
                        onTap: () async {
                          await launchUrl(
                            Uri.parse(
                              _satellite
                                  ? 'https://www.esri.com'
                                  : 'https://www.openstreetmap.org/copyright',
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  _MapCenterPin(lifted: _dragging),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _MapTypeToggle(
                      satellite: _satellite,
                      onChanged: (value) => setState(() => _satellite = value),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Material(
                      color: AppColors.surface,
                      elevation: 2,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(8),
                      child: IconButton(
                        onPressed: _locating ? null : _goToCurrentLocation,
                        tooltip:
                            'installationApplication.use_current_location'.tr(),
                        icon: _locating
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(LucideIcons.locate_fixed),
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            color: AppColors.surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'installationApplication.drag_map_hint'.tr(),
                      textAlign: TextAlign.center,
                      style: AppTheme.caption(),
                    ),
                    if (_gpsFix?.accuracyMeters != null && !_pinMovedAfterGps) ...[
                      const SizedBox(height: 6),
                      Text(
                        switch (installationAccuracyBand(
                          _gpsFix!.accuracyMeters!,
                        )) {
                          InstallationAccuracyBand.good =>
                            'installationApplication.location_accuracy_good',
                          InstallationAccuracyBand.warning =>
                            'installationApplication.location_accuracy_warning',
                          InstallationAccuracyBand.retry =>
                            'installationApplication.location_accuracy_retry',
                        }
                            .tr(
                          namedArgs: {
                            'meters':
                                _gpsFix!.accuracyMeters!.round().toString(),
                          },
                        ),
                        textAlign: TextAlign.center,
                        style: AppTheme.caption(
                          color: installationAccuracyBand(
                                    _gpsFix!.accuracyMeters!,
                                  ) ==
                                  InstallationAccuracyBand.retry
                              ? AppColors.error
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                    if (_locationError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _locationError!,
                        textAlign: TextAlign.center,
                        style: AppTheme.fieldError(),
                      ),
                    ],
                    if (_locationFailure ==
                        InstallationLocationFailure.permissionDeniedForever)
                      TextButton(
                        onPressed: _locating ? null : _openAppSettings,
                        child: Text(
                          'installationApplication.location_open_app_settings'
                              .tr(),
                        ),
                      ),
                    if (_locationFailure == InstallationLocationFailure.timeout ||
                        _gpsAccuracyBlocksConfirm)
                      TextButton(
                        onPressed: _locating ? null : _goToCurrentLocation,
                        child: Text(
                          'installationApplication.location_retry'.tr(),
                        ),
                      ),
                    const SizedBox(height: 10),
                    AppButton(
                      label: 'installationApplication.confirm_location'.tr(),
                      icon: LucideIcons.check,
                      onPressed: _canConfirm && !_gpsAccuracyBlocksConfirm
                          ? _confirm
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapTypeToggle extends StatelessWidget {
  const _MapTypeToggle({
    required this.satellite,
    required this.onChanged,
  });

  final bool satellite;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MapTypeChip(
              label: 'installationApplication.map_type_map'.tr(),
              selected: !satellite,
              onTap: () => onChanged(false),
            ),
            _MapTypeChip(
              label: 'installationApplication.map_type_satellite'.tr(),
              selected: satellite,
              onTap: () => onChanged(true),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapCenterPin extends StatelessWidget {
  const _MapCenterPin({required this.lifted});

  final bool lifted;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: FractionalTranslation(
          translation: const Offset(0, -0.5),
          child: SizedBox(
            width: 44,
            height: 72,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  scale: lifted ? 0.5 : 1,
                  child: Container(
                    width: 16,
                    height: 6,
                    decoration: BoxDecoration(
                      color: const Color(0x73000000),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                AnimatedSlide(
                  duration: const Duration(milliseconds: 200),
                  curve: lifted ? Curves.easeOut : Curves.easeOutBack,
                  offset: lifted ? const Offset(0, -0.42) : Offset.zero,
                  child: const CustomPaint(
                    size: Size(34, 48),
                    painter: _LocationPinPainter(),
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

class _LocationPinPainter extends CustomPainter {
  const _LocationPinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final headRadius = width / 2;
    final path = ui.Path()
      ..moveTo(width / 2, height - 1)
      ..cubicTo(
        width * 0.12,
        height * 0.62,
        0,
        height * 0.36,
        0,
        headRadius,
      )
      ..arcToPoint(
        Offset(width, headRadius),
        radius: Radius.circular(headRadius),
        clockwise: true,
      )
      ..cubicTo(
        width,
        height * 0.36,
        width * 0.88,
        height * 0.62,
        width / 2,
        height - 1,
      )
      ..close();

    canvas.drawShadow(path, const Color(0xFF000000), 2, false);
    canvas.drawPath(path, Paint()..color = AppColors.primary);
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      Offset(width / 2, headRadius),
      headRadius * 0.32,
      Paint()..color = AppColors.surface,
    );
  }

  @override
  bool shouldRepaint(covariant _LocationPinPainter oldDelegate) => false;
}

class _MapTypeChip extends StatelessWidget {
  const _MapTypeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: AppTheme.english(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.onPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
