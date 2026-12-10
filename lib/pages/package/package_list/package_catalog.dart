/// Package list catalogs. Order is the tab order.
enum PackageCatalog {
  cgNet,
  ftth,
  cg;

  static PackageCatalog? tryParse(String? raw) {
    for (final catalog in values) {
      if (catalog.name == raw) return catalog;
    }
    return null;
  }

  String get labelKey => switch (this) {
        PackageCatalog.cgNet => 'package.tab_cg_net',
        PackageCatalog.ftth => 'package.tab_ftth',
        PackageCatalog.cg => 'package.tab_cg_router',
      };

  /// Installation form service type. CG-NET is bought from the wallet instead.
  String? get installationServiceType => switch (this) {
        PackageCatalog.cgNet => null,
        PackageCatalog.ftth => 'FTTH',
        PackageCatalog.cg => 'CG',
      };
}
