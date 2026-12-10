import 'package:flutter/material.dart';

/// Template color for a package card.
///
/// A CMS hex value wins. An empty or invalid value falls back to the
/// rotating palette so a product without a template color still has one.
class PackageColor {
  PackageColor._();

  static const List<Color> fallbacks = [
    Color(0xFF1FBF5A),
    Color(0xFFF43D7A),
    Color(0xFF8B4DFF),
  ];

  static Color fallbackAt(int index) => fallbacks[index % fallbacks.length];

  static Color resolve({String? hex, int fallbackIndex = 0}) {
    return parse(hex) ?? fallbackAt(fallbackIndex);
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
