import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/offline_navigation.dart';
import '../../../models/package_model/package_model.dart';
import 'package_catalog.dart';
import 'package_list_repository.dart';

enum PackageListStatus { loading, empty, data, error }

class PackageCatalogSnapshot {
  const PackageCatalogSnapshot({
    this.status = PackageListStatus.loading,
    this.packages = const [],
    this.errorMessage,
  });

  final PackageListStatus status;
  final List<PackageModel> packages;
  final String? errorMessage;
}

class CatalogPackageMatch {
  const CatalogPackageMatch(this.model, this.index);

  final PackageModel model;
  final int index;
}

class PackageListState {
  PackageListState({Map<PackageCatalog, PackageCatalogSnapshot>? catalogs})
      : catalogs = catalogs ??
            {
              for (final catalog in PackageCatalog.values)
                catalog: const PackageCatalogSnapshot(),
            };

  final Map<PackageCatalog, PackageCatalogSnapshot> catalogs;

  PackageCatalogSnapshot of(PackageCatalog catalog) =>
      catalogs[catalog] ?? const PackageCatalogSnapshot();

  /// CG-NET rows. The home strip reads this list.
  List<PackageModel> get packages => of(PackageCatalog.cgNet).packages;

  PackageListStatus get status => of(PackageCatalog.cgNet).status;

  String? get errorMessage => of(PackageCatalog.cgNet).errorMessage;

  bool get isAnyLoading => catalogs.values.any(
        (snapshot) => snapshot.status == PackageListStatus.loading,
      );

  PackageListState replace(
    PackageCatalog catalog,
    PackageCatalogSnapshot snapshot,
  ) {
    return PackageListState(catalogs: {...catalogs, catalog: snapshot});
  }

  CatalogPackageMatch? find(String id, {String? catalog}) {
    final preferred = PackageCatalog.tryParse(catalog);
    final order = [
      if (preferred != null) preferred,
      ...PackageCatalog.values.where((item) => item != preferred),
    ];
    for (final item in order) {
      final list = of(item).packages;
      for (var i = 0; i < list.length; i++) {
        if (list[i].id == id) return CatalogPackageMatch(list[i], i);
      }
    }
    return null;
  }
}

class _LoadOutcome {
  const _LoadOutcome({this.offlineKept = false, this.offlineFailed = false});

  final bool offlineKept;
  final bool offlineFailed;
}

class PackageListController extends StateNotifier<PackageListState> {
  PackageListController(this._repository) : super(PackageListState()) {
    load();
  }

  final PackageListRepository _repository;

  /// Returns true when a refresh kept a current list because the network
  /// could not be reached.
  Future<bool> load({bool silent = false, bool rethrowOffline = false}) async {
    final outcomes = await Future.wait([
      for (final catalog in PackageCatalog.values)
        _loadCatalog(catalog, silent: silent),
    ]);
    if (rethrowOffline &&
        outcomes.any((item) => item.offlineFailed || item.offlineKept)) {
      throw const ApiException(ApiFailure.offline);
    }
    return outcomes.any((item) => item.offlineKept);
  }

  Future<_LoadOutcome> _loadCatalog(
    PackageCatalog catalog, {
    required bool silent,
  }) async {
    final current = state.of(catalog);
    final keep = silent && current.packages.isNotEmpty;
    if (!keep) {
      state = state.replace(catalog, const PackageCatalogSnapshot());
    }
    try {
      final packages = await _repository.fetchCatalog(catalog);
      state = state.replace(
        catalog,
        PackageCatalogSnapshot(
          status: packages.isEmpty
              ? PackageListStatus.empty
              : PackageListStatus.data,
          packages: packages,
        ),
      );
      return const _LoadOutcome();
    } on ApiException catch (error) {
      final offline = isUnreachableError(error);
      if (keep && offline) return const _LoadOutcome(offlineKept: true);
      state = state.replace(
        catalog,
        PackageCatalogSnapshot(
          status: PackageListStatus.error,
          errorMessage: storedApiMessage(error, messageKeyOnly: true),
        ),
      );
      return _LoadOutcome(offlineFailed: offline);
    } catch (error) {
      state = state.replace(
        catalog,
        PackageCatalogSnapshot(
          status: PackageListStatus.error,
          errorMessage: error.toString(),
        ),
      );
      return const _LoadOutcome();
    }
  }
}

final packageListControllerProvider =
    StateNotifierProvider<PackageListController, PackageListState>((ref) {
  return PackageListController(ref.watch(packageListRepositoryProvider));
});
