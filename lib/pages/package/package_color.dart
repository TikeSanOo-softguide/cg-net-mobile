import 'package:flutter/material.dart';

import '../../core/theme/app_colors/app_colors.dart';

/// Template color for a package card.
///
/// CMS hex wins. Missing or invalid values use brand primary — the same
/// default the catalog API stores (`#0100CA`).
class PackageColor {
  PackageColor._();

  static Color resolve({String? hex}) {
    return parse(hex) ?? AppColors.primary;
  }

  /// Accepts `#RGB`, `#RRGGBB`, and `#AARRGGBB`, with or without `#`.
  static Color? parse(String? raw) {
    final argb = _argb(raw);
    if (argb == null) return null;
    return Color.fromARGB(
      (argb >> 24) & 0xFF,
      (argb >> 16) & 0xFF,
      (argb >> 8) & 0xFF,
      argb & 0xFF,
    );
  }

  static int? _argb(String? raw) {
    if (raw == null) return null;
    var hex = raw.trim();
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.isEmpty) return null;
    if (hex.length == 3) {
      hex = hex.split('').map((char) => '$char$char').join();
    }
    if (hex.length == 6) hex = 'FF$hex';
    if (hex.length != 8) return null;
    return int.tryParse(hex, radix: 16);
  }
}
