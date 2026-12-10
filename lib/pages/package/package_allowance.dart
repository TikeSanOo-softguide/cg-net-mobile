/// CG-NET `totalData` split for the package card.
///
/// `12G` becomes value `12` and unit `G`. A word such as `Unlimited`
/// stays as the value with no unit. Empty text is omitted.
class PackageAllowance {
  const PackageAllowance({required this.value, this.unit = ''});

  final String value;
  final String unit;

  static final _amount = RegExp(r'^(\d+(?:\.\d+)?)\s*(.*)$');

  static PackageAllowance? parse(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    final match = _amount.firstMatch(text);
    if (match == null) return PackageAllowance(value: text);
    final unit = (match.group(2) ?? '').trim();
    return PackageAllowance(value: match.group(1)!, unit: unit);
  }

  /// CG-NET rows usually have [totalData]. FTTH and CG Router often do not,
  /// so the card falls back to `productSpeed` with an Mbps unit.
  static PackageAllowance? forProduct({
    required String totalData,
    required String speed,
  }) {
    final data = parse(totalData);
    if (data != null) return data;
    return fromSpeed(speed);
  }

  static PackageAllowance? fromSpeed(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    const unit = 'Mbps';
    if (text.toLowerCase().endsWith(unit.toLowerCase())) {
      final value = text.substring(0, text.length - unit.length).trim();
      if (value.isEmpty) return const PackageAllowance(value: unit);
      return PackageAllowance(value: value, unit: unit);
    }
    return PackageAllowance(value: text, unit: unit);
  }
}
