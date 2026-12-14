import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../components/app_button/app_button.dart';
import '../../../components/app_curved_scaffold/app_curved_scaffold.dart';
import '../../../core/theme/app_colors/app_colors.dart';
import '../../../core/theme/app_style/app_style.dart';
import '../../../core/theme/app_theme/app_theme.dart';

class InstallationMapPick {
  const InstallationMapPick({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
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
    extends State<InstallationLocationPickerPage> {
  static const _yangon = LatLng(16.8661, 96.1951);
  static const _streetTiles =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const _satelliteTiles =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const _detailZoom = 18.0;

  final MapController _mapController = MapController();
  late final LatLng _center;
  late bool _canConfirm;
  bool _satellite = false;
  bool _dragging = false;
  bool _locating = false;
  bool _closing = false;
  String? _locationError;

  @override
  void initState() {
    super.initState();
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
    super.dispose();
    _mapController.dispose();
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
    _scheduleMapSetState(() {
      _canConfirm = true;
      _locationError = null;
    });
  }

  Future<void> _goToCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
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
          accuracy: LocationAccuracy.best,
        ),
      );
      if (!_mapActive) return;
      _mapController.move(
        LatLng(position.latitude, position.longitude),
        _detailZoom,
      );
      setState(() => _canConfirm = true);
    } catch (error) {
      if (!_mapActive) return;
      setState(() {
        _locationError = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (_mapActive) setState(() => _locating = false);
    }
  }

  void _closeMap([InstallationMapPick? result]) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(result);
  }

  void _confirm() {
    if (!_canConfirm || _closing) return;
    final center = _mapController.camera.center;
    _closeMap(
      InstallationMapPick(
        latitude: center.latitude,
        longitude: center.longitude,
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
                      initialZoom: _canConfirm ? _detailZoom : 12,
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
                  IgnorePointer(
                    child: Center(
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOut,
                        offset: _dragging
                            ? const Offset(0, -0.18)
                            : Offset.zero,
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: const Icon(
                            Icons.location_pin,
                            size: 44,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ),
                  ),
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
                    if (_locationError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _locationError!,
                        textAlign: TextAlign.center,
                        style: AppTheme.fieldError(),
                      ),
                    ],
                    const SizedBox(height: 10),
                    AppButton(
                      label: 'installationApplication.confirm_location'.tr(),
                      icon: LucideIcons.check,
                      onPressed: _canConfirm ? _confirm : null,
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
