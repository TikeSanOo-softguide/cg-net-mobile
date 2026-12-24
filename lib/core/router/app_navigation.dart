import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Blocks repeated navigation to the same destination inside a short window.
///
/// A fast double-tap fires the tap handler twice before the first route
/// transition finishes. Without a guard, `push` adds the same page twice.
class NavigationGuard {
  NavigationGuard({
    this.window = const Duration(milliseconds: 600),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Duration window;
  final DateTime Function() _now;

  String? _lastTarget;
  DateTime? _lastAt;

  bool allow(String target) {
    if (target.isEmpty) return true;
    final current = _now();
    final lastAt = _lastAt;
    if (_lastTarget == target &&
        lastAt != null &&
        current.difference(lastAt) < window) {
      return false;
    }
    _lastTarget = target;
    _lastAt = current;
    return true;
  }

  void reset() {
    _lastTarget = null;
    _lastAt = null;
  }
}

/// Central push helpers that ignore accidental duplicate taps.
class AppNavigation {
  AppNavigation._();

  static final NavigationGuard _guard = NavigationGuard();

  static bool allow(String target) => _guard.allow(target);

  static Future<T?> pushNamed<T extends Object?>(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, dynamic> queryParameters = const <String, dynamic>{},
    Object? extra,
  }) {
    final router = GoRouter.of(context);
    final location = router.namedLocation(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    );
    if (!_guard.allow(location)) return Future<T?>.value(null);
    return router.pushNamed<T>(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
      extra: extra,
    );
  }

  static Future<T?> pushLocation<T extends Object?>(
    BuildContext context,
    String location, {
    Object? extra,
  }) {
    if (!_guard.allow(location)) return Future<T?>.value(null);
    return GoRouter.of(context).push<T>(location, extra: extra);
  }

  static Future<T?> pushRoute<T extends Object?>(
    BuildContext context,
    Route<T> route, {
    required String target,
  }) {
    if (!_guard.allow('route:$target')) return Future<T?>.value(null);
    return Navigator.of(context).push<T>(route);
  }
}

extension AppNavigationBuildContext on BuildContext {
  Future<T?> pushNamedSafe<T extends Object?>(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, dynamic> queryParameters = const <String, dynamic>{},
    Object? extra,
  }) =>
      AppNavigation.pushNamed<T>(
        this,
        name,
        pathParameters: pathParameters,
        queryParameters: queryParameters,
        extra: extra,
      );

  Future<T?> pushSafe<T extends Object?>(
    String location, {
    Object? extra,
  }) =>
      AppNavigation.pushLocation<T>(this, location, extra: extra);
}

extension AppNavigationGoRouter on GoRouter {
  Future<T?> pushNamedSafe<T extends Object?>(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, dynamic> queryParameters = const <String, dynamic>{},
    Object? extra,
  }) {
    final location = namedLocation(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    );
    if (!AppNavigation.allow(location)) return Future<T?>.value(null);
    return pushNamed<T>(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
      extra: extra,
    );
  }
}
