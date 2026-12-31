import 'dart:convert';
import 'dart:io';

import 'package:cg_net_mobile/components/app_card/app_card.dart';
import 'package:cg_net_mobile/core/router/route_names/route_names.dart';
import 'package:cg_net_mobile/models/package_model/package_model.dart';
import 'package:cg_net_mobile/pages/package/package_list/package_catalog.dart';
import 'package:cg_net_mobile/pages/package/package_list/package_list_page.dart';
import 'package:cg_net_mobile/pages/package/package_list/package_list_repository.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('service cards open only their own catalog and support back',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _PackageRepository();
    final router = await _pumpPage(tester, repository);

    final cards = [
      for (final catalog in [
        PackageCatalog.ftth,
        PackageCatalog.cgNet,
        PackageCatalog.cg
      ])
        _serviceCard(catalog),
    ];
    _expectServiceCardRow(tester, cards);
    expect(repository.requests, isEmpty);
    expect(find.text('Fiber Plan'), findsNothing);

    for (final entry in _PackageRepository.names.entries) {
      await tester.tap(_serviceCard(entry.key));
      await tester.pumpAndSettle();
      expect(find.text('Available packages'), findsOneWidget);
      expect(find.text(entry.value), findsOneWidget);
      for (final other in _PackageRepository.names.values
          .where((name) => name != entry.value)) {
        expect(find.text(other), findsNothing);
      }

      await tester.tap(find.text(entry.value));
      await tester.pumpAndSettle();
      expect(find.text('Detail ${entry.key.name}:plan-1'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Choose your internet service'), findsOneWidget);
      expect(find.text(entry.value), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a service with no plans still opens its empty state',
      (tester) async {
    await _pumpPage(
        tester, _PackageRepository(emptyCatalog: PackageCatalog.cg));
    await tester.tap(_serviceCard(PackageCatalog.cg));
    await tester.pumpAndSettle();

    expect(find.text('CG Router'), findsOneWidget);
    expect(find.text('No packages available'), findsOneWidget);
    expect(find.text('Fiber Plan'), findsNothing);
  });

  testWidgets('service cards stay in one row with large text on a narrow phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(280, 680));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpPage(tester, _PackageRepository());

    _expectServiceCardRow(tester, [
      _serviceCard(PackageCatalog.ftth),
      _serviceCard(PackageCatalog.cgNet),
      _serviceCard(PackageCatalog.cg),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('package cards fit long allowance and period labels in two columns',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpPage(
      tester,
      _PackageRepository(
        fiberPlans: [
          _fiberPlan('ftth-50', 'Fiber 50', 'Unlimited'),
          _fiberPlan('ftth-100', 'Fiber 100', '100 GB'),
        ],
      ),
    );
    await tester.tap(_serviceCard(PackageCatalog.ftth));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Unlimited'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Fiber 50')).dy,
        tester.getTopLeft(find.text('Fiber 100')).dy);
  });
}

PackageModel _fiberPlan(String id, String name, String allowance) =>
    PackageModel.fromCgNetProduct({
      'productID': id,
      'productName': name,
      'productPrice': 15000,
      'monthCycle': 12,
      'monthCycleUnit': ' months validity',
      'totalData': allowance,
    });

void _expectServiceCardRow(WidgetTester tester, List<Finder> cards) {
  for (final card in cards) {
    expect(card, findsOneWidget);
    expect(tester.widget(card), isA<AppCard>());
    final surface = tester.widget<Container>(
      find.descendant(of: card, matching: find.byType(Container)),
    );
    final decoration = surface.decoration! as BoxDecoration;
    expect(decoration.borderRadius, const BorderRadius.all(Radius.circular(3)));
    expect(decoration.border, isNull);
    expect(decoration.boxShadow, isNull);
    expect(tester.getSize(card), tester.getSize(cards.first));
    expect(tester.getTopLeft(card).dy, tester.getTopLeft(cards.first).dy);
    expect(
        find.descendant(of: card, matching: find.byType(Icon)), findsOneWidget);
  }
  for (var index = 1; index < cards.length; index++) {
    expect(tester.getTopLeft(cards[index]).dx,
        greaterThan(tester.getTopRight(cards[index - 1]).dx));
  }
}

Finder _serviceCard(PackageCatalog catalog) =>
    find.byKey(ValueKey('package-service-${catalog.name}'));

Future<GoRouter> _pumpPage(
  WidgetTester tester,
  _PackageRepository repository,
) async {
  final router = GoRouter(
    initialLocation: RoutePaths.packageList,
    routes: [
      GoRoute(
        path: RoutePaths.packageList,
        name: RouteNames.packageList,
        builder: (_, __) => const PackageListPage(),
        routes: [
          GoRoute(
            path: 'catalog/:catalog',
            name: RouteNames.packageCatalog,
            builder: (_, state) => PackageListPage(
              catalog: PackageCatalog.tryParse(state.pathParameters['catalog']),
            ),
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.packageDetail,
        name: RouteNames.packageDetail,
        builder: (_, state) => Scaffold(
          body: Text(
            'Detail ${state.uri.queryParameters['catalog']}:${state.pathParameters['id']}',
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [packageListRepositoryProvider.overrideWithValue(repository)],
      child: EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('my'), Locale('zh')],
        path: 'assets/translations',
        assetLoader: const _TranslationLoader(),
        startLocale: const Locale('en'),
        saveLocale: false,
        child: Builder(
          builder: (context) => MaterialApp.router(
            routerConfig: router,
            locale: context.locale,
            localizationsDelegates: context.localizationDelegates,
            supportedLocales: context.supportedLocales,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('Choose your internet service'), findsOneWidget);
  return router;
}

class _TranslationLoader extends AssetLoader {
  const _TranslationLoader();

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async =>
      jsonDecode(File('$path/${locale.languageCode}.json').readAsStringSync())
          as Map<String, dynamic>;
}

class _PackageRepository implements PackageListRepository {
  _PackageRepository({this.emptyCatalog, this.fiberPlans});

  static const names = {
    PackageCatalog.ftth: 'Fiber Plan',
    PackageCatalog.cgNet: 'Data Plan',
    PackageCatalog.cg: 'Router Plan',
  };

  final PackageCatalog? emptyCatalog;
  final List<PackageModel>? fiberPlans;
  final requests = <PackageCatalog>[];

  @override
  Future<List<PackageModel>> fetchCatalog(PackageCatalog catalog) async {
    requests.add(catalog);
    if (catalog == emptyCatalog) return [];
    if (catalog == PackageCatalog.ftth && fiberPlans != null) {
      return fiberPlans!;
    }
    return [
      PackageModel.fromCgNetProduct({
        'productID': 'plan-1',
        'productName': names[catalog],
        'productPrice': 10000,
        'monthCycle': 1,
        'monthCycleUnit': 'M',
      }),
    ];
  }
}
