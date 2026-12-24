import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_slot.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_configuration.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_frequency_controller.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_manager.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_sdk.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

class _Banner implements PzdBannerHandle {
  _Banner(this.rectangle);
  final bool rectangle;
  @override
  int get width => 300;
  @override
  int get height => rectangle ? 250 : 50;
  @override
  Widget view() => const SizedBox(key: Key('fake-ad'));
  @override
  void dispose() {}
}

class _Interstitial implements PzdInterstitialHandle {
  final done = Completer<void>();
  VoidCallback? onShown;
  int shows = 0;
  int disposals = 0;

  @override
  Future<void> show({required VoidCallback onShown}) {
    shows++;
    this.onShown = onShown;
    return done.future;
  }

  @override
  void dispose() => disposals++;
}

class _Native implements PzdNativeHandle {
  int disposals = 0;
  @override
  double get height => 312;
  @override
  Widget view() => const SizedBox(
    key: Key('fake-native-ad'),
    height: 312,
    child: Text('Advertisement'),
  );
  @override
  void dispose() => disposals++;
}

class _Sdk implements PzdAdSdk {
  bool consent = true;
  bool fill = true;
  int initializations = 0;
  int bannerLoads = 0;
  int nativeLoads = 0;
  int interstitialLoads = 0;
  int impressions = 0;
  String? lastNativeUnitId;
  String? lastNativeLabel;
  _Interstitial? last;
  _Native? lastNative;

  @override
  Future<bool> gatherConsent(bool Function() safeToPresent) async =>
      safeToPresent() && consent;

  @override
  Future<bool> privacyOptionsRequired() async => true;

  @override
  Future<bool> showPrivacyOptions() async => consent;

  @override
  Future<void> initialize() async => initializations++;

  @override
  Future<PzdBannerHandle?> loadBanner({
    required String unitId,
    required int width,
    required bool rectangle,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async {
    if (!canLoad()) return null;
    expect(unitId, startsWith('ca-app-pub-3940256099942544/'));
    bannerLoads++;
    return fill ? _Banner(rectangle) : null;
  }

  @override
  Future<PzdInterstitialHandle?> loadInterstitial(String unitId) async {
    expect(unitId, startsWith('ca-app-pub-3940256099942544/'));
    interstitialLoads++;
    if (!fill) return null;
    return last = _Interstitial();
  }

  @override
  Future<PzdNativeHandle?> loadNative({
    required String unitId,
    required String attributionLabel,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async {
    if (!canLoad()) return null;
    expect(unitId, startsWith('ca-app-pub-3940256099942544/'));
    expect(unitId, isNot(contains('2182941611607413')));
    nativeLoads++;
    lastNativeUnitId = unitId;
    lastNativeLabel = attributionLabel;
    if (!fill) return null;
    onImpression();
    impressions++;
    return lastNative = _Native();
  }
}

Future<void> _flush() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<PzdAdFrequencyController> _ledger(int count) async {
  final ledger = PzdAdFrequencyController(MemoryKvStore());
  for (var i = 1; i <= count; i++) {
    await ledger.recordCompletion(i.toRadixString(16).padLeft(64, '0'));
  }
  return ledger;
}

PzdAdManager _manager(_Sdk sdk, PzdAdFrequencyController ledger) =>
    PzdAdManager(
      configuration: PzdAdConfiguration.resolve(
        platform: PzdAdPlatform.ios,
        runtimeEnvironment: 'staging',
        diagnosticEnvironment: 'staging',
        stagingBaseUrl: 'https://test.invalid',
        isDebug: false,
        isAutomatedTest: false,
        testAdsEnabled: true,
      ),
      sdk: sdk,
      frequency: () async => ledger,
    );

void main() {
  test('consent denial does not initialize or request ads', () async {
    final sdk = _Sdk()..consent = false;
    final manager = _manager(sdk, await _ledger(10));
    addTearDown(manager.dispose);
    await manager.initializeIfSafe(() => true);
    expect(sdk.initializations, 0);
    expect(await manager.loadBanner(PzdAdPlacement.homeBanner, 320), isNull);
    await manager.preload();
    expect(sdk.interstitialLoads, 0);
  });

  test(
    'no-fill continues immediately, preserves pending eligibility',
    () async {
      final sdk = _Sdk()..fill = false;
      final ledger = await _ledger(10);
      final manager = _manager(sdk, ledger);
      addTearDown(manager.dispose);
      await manager.initializeIfSafe(() => true);
      await _flush();
      var navigations = 0;
      await manager.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        action: () => navigations++,
      );
      expect(navigations, 1);
      expect((await ledger.snapshot())!.stage, 0);
      expect((await ledger.snapshot())!.eligible, isTrue);
    },
  );

  test(
    'only confirmed show advances cadence; rapid taps continue once',
    () async {
      final sdk = _Sdk();
      final ledger = await _ledger(10);
      final manager = _manager(sdk, ledger);
      addTearDown(manager.dispose);
      await manager.initializeIfSafe(() => true);
      await _flush();
      final ad = sdk.last!;
      var navigations = 0;
      final first = manager.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        action: () => navigations++,
      );
      await _flush();
      expect(ad.shows, 1);
      expect(navigations, 0);
      await manager.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        action: () => navigations++,
      );
      ad.onShown!();
      ad.onShown!();
      ad.done.complete();
      await first;
      expect(navigations, 1);
      expect(ad.disposals, 1);
      final state = (await ledger.snapshot())!;
      expect(state.stage, 1);
      expect(state.nextEligible, 18);
    },
  );

  test('failed presentation and stale route never double navigate', () async {
    final sdk = _Sdk();
    final ledger = await _ledger(10);
    final manager = _manager(sdk, ledger);
    addTearDown(manager.dispose);
    await manager.initializeIfSafe(() => true);
    await _flush();
    final ad = sdk.last!;
    var current = true;
    var navigations = 0;
    final first = manager.continueAfterResult(
      boundary: 10,
      stillCurrent: () => current,
      action: () => navigations++,
    );
    await _flush();
    current = false;
    ad.done.complete();
    await first;
    expect(navigations, 0);
    expect((await ledger.snapshot())!.stage, 0);
    expect((await ledger.snapshot())!.nextEligible, 11);
  });

  test(
    'kill switch invalidates cached SDK ad and permits normal navigation',
    () async {
      final sdk = _Sdk();
      final ledger = await _ledger(10);
      final manager = _manager(sdk, ledger);
      addTearDown(manager.dispose);
      await manager.initializeIfSafe(() => true);
      await _flush();
      final ad = sdk.last!;
      manager.updatePolicy(
        masterEnabled: false,
        flags: {for (final p in PzdAdPlacement.values) p: true},
        cadence: const PzdAdCadence(),
      );
      expect(ad.disposals, 1);
      var navigations = 0;
      await manager.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        action: () => navigations++,
      );
      expect(ad.shows, 0);
      expect(navigations, 1);
      expect(await manager.loadBanner(PzdAdPlacement.homeBanner, 320), isNull);
    },
  );

  test('a stale screen cannot request a banner', () async {
    final sdk = _Sdk();
    final manager = _manager(sdk, await _ledger(0));
    addTearDown(manager.dispose);
    await manager.initializeIfSafe(() => true);
    expect(
      await manager.loadBanner(
        PzdAdPlacement.homeBanner,
        320,
        stillActive: () => false,
      ),
      isNull,
    );
    expect(sdk.bannerLoads, 0);
  });

  test(
    'same result boundary cannot show a later loaded interstitial',
    () async {
      final sdk = _Sdk();
      final ledger = await _ledger(10);
      final manager = _manager(sdk, ledger);
      addTearDown(manager.dispose);
      await manager.initializeIfSafe(() => true);
      await _flush();
      final ad = sdk.last!;
      var navigations = 0;
      await manager.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        safeToPresent: () => false,
        action: () => navigations++,
      );
      await manager.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        action: () => navigations++,
      );
      expect(ad.shows, 0);
      expect(navigations, 2);
      expect((await ledger.snapshot())!.eligible, isTrue);
    },
  );

  test(
    'privacy withdrawal invalidates loaded ad and blocks requests',
    () async {
      final sdk = _Sdk();
      final manager = _manager(sdk, await _ledger(10));
      addTearDown(manager.dispose);
      await manager.initializeIfSafe(() => true);
      await _flush();
      final ad = sdk.last!;
      sdk.consent = false;
      await manager.showPrivacyOptions();
      expect(ad.disposals, 1);
      expect(manager.unitId(PzdAdPlacement.homeBanner), isNull);
    },
  );

  test('remote cadence cannot shorten approved minimums', () async {
    final ledger = await _ledger(9);
    final cadence = PzdAdCadence.clamped(first: 1, second: 1, recurring: 1);
    expect((await ledger.snapshot(cadence: cadence))!.eligible, isFalse);
    await ledger.recordCompletion('a'.padLeft(64, '0'));
    expect(await ledger.reservePresentation(10, cadence: cadence), isTrue);
    await ledger.confirmPresentation(10);
    expect((await ledger.snapshot(cadence: cadence))!.nextEligible, 18);
  });
  testWidgets(
    'active adaptive banner is stable across rebuilds and hides on kill switch',
    (tester) async {
      final sdk = _Sdk();
      final manager = _manager(sdk, PzdAdFrequencyController(MemoryKvStore()));
      await manager.initializeIfSafe(() => true);
      final revision = ValueNotifier<int>(0);
      await tester.pumpWidget(
        MaterialApp(
          home: PzdAdScope(
            manager: manager,
            child: TournamentLocale(
              locale: const Locale('en'),
              child: Scaffold(
                body: ValueListenableBuilder<int>(
                  valueListenable: revision,
                  builder: (context, _, _) => const Center(
                    child: SizedBox(
                      width: 380,
                      child: PzdAdSlot(
                        placement: PzdAdPlacement.leaderboardBanner,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('fake-ad')), findsOneWidget);
      expect(sdk.bannerLoads, 1);
      revision.value++;
      await tester.pump();
      expect(sdk.bannerLoads, 1);
      manager.updatePolicy(
        masterEnabled: false,
        flags: {for (final p in PzdAdPlacement.values) p: true},
        cadence: const PzdAdCadence(),
      );
      await tester.pump();
      expect(find.byKey(const Key('fake-ad')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      revision.dispose();
      manager.dispose();
    },
  );

  testWidgets('MREC requires room and retains exact SDK creative size', (
    tester,
  ) async {
    final sdk = _Sdk();
    final manager = _manager(sdk, PzdAdFrequencyController(MemoryKvStore()));
    await manager.initializeIfSafe(() => true);
    Widget screen(double width, double height) => MaterialApp(
      home: PzdAdScope(
        manager: manager,
        child: TournamentLocale(
          locale: const Locale('en'),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: const Center(
                  child: PzdAdSlot(placement: PzdAdPlacement.practiceSelection),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(screen(330, 400));
    await tester.pump();
    expect(sdk.bannerLoads, 0);
    await tester.pumpWidget(screen(380, 240));
    await tester.pump();
    expect(sdk.bannerLoads, 0);
    await tester.pumpWidget(screen(380, 340));
    await tester.pump();
    await tester.pump();
    expect(sdk.bannerLoads, 1);
    expect(
      tester.getSize(find.byKey(const Key('fake-ad'))),
      const Size(300, 250),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    manager.dispose();
  });

  testWidgets(
    'results banner uses an independent placement switch and collapses when disabled',
    (tester) async {
      final sdk = _Sdk();
      final manager = _manager(sdk, PzdAdFrequencyController(MemoryKvStore()));
      await manager.initializeIfSafe(() => true);
      const slotKey = Key('results-slot-test');
      await tester.pumpWidget(
        MaterialApp(
          home: PzdAdScope(
            manager: manager,
            child: TournamentLocale(
              locale: const Locale('en'),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 340,
                    child: const PzdAdSlot(
                      key: slotKey,
                      placement: PzdAdPlacement.tournamentResultsBanner,
                      topGap: 24,
                      horizontalPadding: 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('fake-ad')), findsOneWidget);
      expect(tester.getSize(find.byKey(slotKey)).height, greaterThan(74));
      manager.updatePolicy(
        masterEnabled: true,
        flags: {
          for (final placement in PzdAdPlacement.values)
            placement: placement != PzdAdPlacement.tournamentResultsBanner,
        },
        cadence: const PzdAdCadence(),
      );
      await tester.pump();
      expect(find.byKey(const Key('fake-ad')), findsNothing);
      expect(tester.getSize(find.byKey(slotKey)).height, 0);
      expect(manager.unitId(PzdAdPlacement.homeBanner), isNotNull);
      expect(manager.unitId(PzdAdPlacement.homeNative), isNotNull);
      expect(manager.unitId(PzdAdPlacement.leaderboardBanner), isNotNull);
      expect(await manager.loadBanner(PzdAdPlacement.homeNative, 320), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      manager.dispose();
    },
  );
}
