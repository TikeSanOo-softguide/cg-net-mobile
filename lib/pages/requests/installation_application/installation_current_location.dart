import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:geolocator/geolocator.dart';

const installationGpsTimeout = Duration(seconds: 30);
const installationGoodAccuracyMeters = 20.0;
const installationAcceptAccuracyMeters = 50.0;
const installationAcceptAfter = Duration(seconds: 8);
const installationCoordinateDecimals = 7;

enum InstallationLocationFailure {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeout,
}

enum InstallationAccuracyBand { good, warning, retry }

class InstallationGpsFix {
  const InstallationGpsFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final DateTime capturedAt;
}

class InstallationLocationException implements Exception {
  const InstallationLocationException(this.failure);

  final InstallationLocationFailure failure;
}

class InstallationLocationClient {
  const InstallationLocationClient();

  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  Future<bool> isServiceEnabled() => Geolocator.isLocationServiceEnabled();

  /// GPS plus Wi-Fi and cell, through the platform fused provider.
  Stream<Position> positionSamples() {
    return Geolocator.getPositionStream(
      locationSettings: fusedLocationSettings(Platform.operatingSystem),
    );
  }
}

/// Android uses Play Services fused location. iOS uses Core Location.
/// Both combine satellite GPS with network location.
LocationSettings fusedLocationSettings(String platform) {
  switch (platform) {
    case 'android':
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        forceLocationManager: false,
        intervalDuration: const Duration(seconds: 1),
        distanceFilter: 0,
      );
    case 'ios':
      return AppleSettings(
        accuracy: LocationAccuracy.best,
        activityType: ActivityType.other,
        distanceFilter: 0,
      );
    default:
      return const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      );
  }
}

Position betterInstallationPosition(Position? current, Position next) {
  if (current == null) return next;
  final nextKnown = next.accuracy.isFinite && next.accuracy >= 0;
  final currentKnown = current.accuracy.isFinite && current.accuracy >= 0;
  if (nextKnown && !currentKnown) return next;
  if (!nextKnown && currentKnown) return current;
  if (nextKnown && currentKnown && next.accuracy < current.accuracy) {
    return next;
  }
  return current;
}

InstallationAccuracyBand installationAccuracyBand(double meters) {
  if (meters <= 20) return InstallationAccuracyBand.good;
  if (meters <= 50) return InstallationAccuracyBand.warning;
  return InstallationAccuracyBand.retry;
}

double roundInstallationCoordinate(double value) {
  return double.parse(value.toStringAsFixed(installationCoordinateDecimals));
}

double roundInstallationAccuracy(double meters) {
  return double.parse(meters.toStringAsFixed(2));
}

bool installationLocationLabelIsPlaceholder(String label) {
  final value = label.trim();
  if (value.isEmpty) return false;
  final blocked = <String>{
    'installationApplication.location_name_loading'.tr(),
    'installationApplication.location_name_unavailable'.tr(),
    'installationApplication.location_name_loading',
    'installationApplication.location_name_unavailable',
  };
  return blocked.contains(value);
}

String? installationLocationLabelForSubmit(String label) {
  final value = label.trim();
  if (value.isEmpty || installationLocationLabelIsPlaceholder(value)) {
    return null;
  }
  return value;
}

/// Permission is requested before the GPS switch is checked.
/// Samples keep arriving until the fix is within 20 m, a usable fix has
/// settled, or the listen window ends. A complete miss is retried once.
Future<InstallationGpsFix> readCurrentLocation({
  InstallationLocationClient client = const InstallationLocationClient(),
  int attempts = 2,
  Duration listenFor = installationGpsTimeout,
  Duration acceptAfter = installationAcceptAfter,
}) async {
  var permission = await client.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await client.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    throw const InstallationLocationException(
      InstallationLocationFailure.permissionDeniedForever,
    );
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw const InstallationLocationException(
      InstallationLocationFailure.permissionDenied,
    );
  }

  if (!await client.isServiceEnabled()) {
    throw const InstallationLocationException(
      InstallationLocationFailure.serviceDisabled,
    );
  }

  Object? lastError;
  final tries = attempts < 1 ? 1 : attempts;
  for (var attempt = 0; attempt < tries; attempt++) {
    try {
      final position = await _bestSample(
        client.positionSamples(),
        listenFor: listenFor,
        acceptAfter: acceptAfter,
      );
      if (position == null) {
        lastError = TimeoutException('location');
        continue;
      }
      return InstallationGpsFix(
        latitude: roundInstallationCoordinate(position.latitude),
        longitude: roundInstallationCoordinate(position.longitude),
        accuracyMeters: position.accuracy.isFinite && position.accuracy >= 0
            ? roundInstallationAccuracy(position.accuracy)
            : null,
        capturedAt: position.timestamp.toUtc(),
      );
    } on TimeoutException catch (error) {
      lastError = error;
    } on LocationServiceDisabledException {
      throw const InstallationLocationException(
        InstallationLocationFailure.serviceDisabled,
      );
    } on PermissionDeniedException {
      throw const InstallationLocationException(
        InstallationLocationFailure.permissionDenied,
      );
    } catch (error) {
      lastError = error;
    }
  }
  if (lastError is TimeoutException) {
    throw const InstallationLocationException(
      InstallationLocationFailure.timeout,
    );
  }
  throw const InstallationLocationException(
    InstallationLocationFailure.timeout,
  );
}

Future<Position?> _bestSample(
  Stream<Position> samples, {
  required Duration listenFor,
  required Duration acceptAfter,
}) async {
  final started = DateTime.now();
  Position? best;
  final done = Completer<Position?>();
  late final StreamSubscription<Position> subscription;
  final timer = Timer(listenFor, () {
    if (!done.isCompleted) done.complete(best);
  });

  subscription = samples.listen(
    (position) {
      best = betterInstallationPosition(best, position);
      final accuracy = position.accuracy;
      final known = accuracy.isFinite && accuracy >= 0;
      final elapsed = DateTime.now().difference(started);
      final good = known && accuracy <= installationGoodAccuracyMeters;
      final settled = known &&
          accuracy <= installationAcceptAccuracyMeters &&
          elapsed >= acceptAfter;
      if ((good || settled) && !done.isCompleted) {
        done.complete(best);
      }
    },
    onError: (Object error, StackTrace stack) {
      if (done.isCompleted) return;
      if (best != null) {
        done.complete(best);
      } else {
        done.completeError(error, stack);
      }
    },
    onDone: () {
      if (!done.isCompleted) done.complete(best);
    },
  );

  try {
    return await done.future;
  } finally {
    timer.cancel();
    await subscription.cancel();
  }
}

String installationLocationFailureMessage(InstallationLocationFailure failure) {
  return switch (failure) {
    InstallationLocationFailure.serviceDisabled =>
      'installationApplication.location_service_disabled'.tr(),
    InstallationLocationFailure.permissionDenied =>
      'installationApplication.location_permission_denied'.tr(),
    InstallationLocationFailure.permissionDeniedForever =>
      'installationApplication.location_permission_denied_forever'.tr(),
    InstallationLocationFailure.timeout =>
      'installationApplication.location_timeout'.tr(),
  };
}
