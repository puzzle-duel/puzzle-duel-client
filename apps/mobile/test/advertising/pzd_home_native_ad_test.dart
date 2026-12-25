import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_configuration.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_frequency_controller.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_manager.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_sdk.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_home_native_ad.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_native_ad_container.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

import '../progression/load_material_fonts.dart';

class _Native implements PzdNativeHandle {
  _Native(this.id);
  final String id;
  int disposals = 0;
  @override
  double get height => 312;
  @override
  Widget view() => ColoredBox(
    key: Key('fake-native-ad-$id'),
    color: GameTokens.surface,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text(
                'Reklam',
                style: TextStyle(
                  color: GameTokens.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Roboto',
                ),
              ),
              Spacer(),
              Text(
                'AdChoices',
                style: TextStyle(
                  color: GameTokens.textMuted,
                  fontSize: 11,
                  fontFamily: 'Roboto',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Expanded(
            child: ColoredBox(
              color: GameTokens.surfaceHigh,
              child: Center(
                child: Text(
                  'Native media',
                  style: TextStyle(
                    color: GameTokens.textPrimary,
                    fontFamily: 'Roboto',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(
                width: 40,
                height: 40,
                child: ColoredBox(color: GameTokens.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Puzzle Duel $id',
                  style: const TextStyle(
                    color: GameTokens.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Roboto',
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: GameTokens.accent,
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    'Open',
                    style: TextStyle(
                      color: GameTokens.bgDeep,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Roboto',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  @override
  void dispose() => disposals++;
}

class _Sdk implements PzdAdSdk {
  bool consent = true;
  bool fill = true;
  bool networkError = false;
  Completer<void>? gate;
  int initializations = 0;
  int nativeLoads = 0;
  int impressions = 0;
  int _nextId = 0;
  final List<_Native> natives = [];
  _Native? lastNative;

  @override
  Future<bool> gatherConsent(bool Function() safeToPresent) async =>
      safeToPresent() && consent;

  @override
  Future<bool> privacyOptionsRequired() async => false;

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
  }) async => null;

  @override
  Future<PzdInterstitialHandle?> loadInterstitial(String unitId) async => null;

  @override
  Future<PzdNativeHandle?> loadNative({
    required String unitId,
    required String attributionLabel,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async {
    if (!canLoad()) return null;
    expect(unitId, 'ca-app-pub-3940256099942544/3986624511');
    nativeLoads++;
    final wait = gate;
    if (wait != null) await wait.future;
    if (!canLoad()) return null;
    if (networkError) {
      throw StateError('network');
    }
    if (!fill) return null;
    onImpression();
    impressions++;
    final native = _Native('${_nextId++}');
    natives.add(native);
    return lastNative = native;
  }
}

PzdAdManager _manager(_Sdk sdk) => PzdAdManager(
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
  frequency: () async => PzdAdFrequencyController(MemoryKvStore()),
);

Widget _app(
  PzdAdManager manager, {
  Locale locale = const Locale('tr'),
  Widget child = const PzdHomeNativeAd(),
}) => MaterialApp(
  home: PzdAdScope(
    manager: manager,
    child: TournamentLocale(
      locale: locale,
      child: Scaffold(
        backgroundColor: GameTokens.bgDeep,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: RepaintBoundary(
            key: const Key('home-native-capture'),
            child: child,
          ),
        ),
      ),
    ),
  ),
);

Future<void> _pumpSlot(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

Future<void> _finishCrossfade(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 250));
}

void _invalidateKeepingHomeNative(PzdAdManager manager) {
  manager.updatePolicy(
    masterEnabled: true,
    flags: {
      for (final placement in PzdAdPlacement.values)
        placement: placement != PzdAdPlacement.leaderboardBanner,
    },
    cadence: const PzdAdCadence(),
  );
}

double _containerHeight(WidgetTester tester, {String slotId = 'home'}) {
  return tester.getSize(find.byKey(Key('native-ad-container-$slotId'))).height;
}

void main() {
  setUpAll(loadMaterialFontsForGoldens);

  testWidgets('successful native load shows the NativeAd card', (tester) async {
    final sdk = _Sdk();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    expect(sdk.initializations, 1);
    expect(sdk.nativeLoads, 1);
    expect(sdk.impressions, 1);
    expect(find.byKey(const Key('home-native-ad')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad-0')), findsOneWidget);
    expect(find.text('Reklam'), findsWidgets);
    expect(find.byKey(const Key('home-adaptive-banner')), findsNothing);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsNothing);

    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('home-native-capture')),
    );
    expect(boundary.size.width, greaterThan(0));
    expect(boundary.size.height, greaterThan(0));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('/opt/cursor/artifacts/home-native-ad-card.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  });

  testWidgets('no-fill shows the Puzzle Duel motto fallback', (tester) async {
    final sdk = _Sdk()..fill = false;
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    await _finishCrossfade(tester);
    expect(sdk.nativeLoads, 1);
    expect(find.byKey(const Key('home-native-ad')), findsNothing);
    expect(find.byKey(const Key('fake-native-ad-0')), findsNothing);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsOneWidget);
    expect(find.text(PzdNativeAdContainer.mottoTitle), findsOneWidget);
    expect(find.text(PzdNativeAdContainer.mottoBrand), findsOneWidget);
    expect(find.text(PzdNativeAdContainer.mottoSubtitle), findsOneWidget);
    expect(find.byKey(const Key('native-ad-skeleton-home')), findsNothing);
  });

  testWidgets('network failure shows the motto fallback', (tester) async {
    final sdk = _Sdk()..networkError = true;
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    await _finishCrossfade(tester);
    expect(sdk.nativeLoads, 1);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad-0')), findsNothing);
    expect(find.text(PzdNativeAdContainer.mottoTitle), findsOneWidget);
  });

  testWidgets('a delayed first load shows the skeleton', (tester) async {
    final sdk = _Sdk()..gate = Completer<void>();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    expect(find.byKey(const Key('native-ad-skeleton-home')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad-0')), findsNothing);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsNothing);
    sdk.gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('home-native-ad')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad-0')), findsOneWidget);
  });

  testWidgets('retry after fallback swaps to NativeAd without a skeleton', (
    tester,
  ) async {
    final sdk = _Sdk()..fill = false;
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    await _finishCrossfade(tester);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsOneWidget);

    sdk.fill = true;
    sdk.gate = Completer<void>();
    _invalidateKeepingHomeNative(manager);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('native-ad-fallback-home')), findsOneWidget);
    expect(find.byKey(const Key('native-ad-skeleton-home')), findsNothing);

    sdk.gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('home-native-ad')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad-0')), findsOneWidget);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsNothing);
  });

  testWidgets('reopening the screen reloads and disposes the previous ad', (
    tester,
  ) async {
    final sdk = _Sdk();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    final first = sdk.lastNative!;
    expect(find.byKey(const Key('fake-native-ad-0')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(first.disposals, 1);

    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    expect(sdk.nativeLoads, 2);
    expect(find.byKey(const Key('fake-native-ad-1')), findsOneWidget);
    expect(sdk.natives[1].disposals, 0);
  });

  testWidgets('two native slots keep independent state and handles', (
    tester,
  ) async {
    final sdk = _Sdk();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    final showHome = ValueNotifier(true);
    addTearDown(showHome.dispose);
    await tester.pumpWidget(
      _app(
        manager,
        child: ValueListenableBuilder<bool>(
          valueListenable: showHome,
          builder: (context, visible, _) {
            return SingleChildScrollView(
              child: Column(
                children: [
                  if (visible)
                    const PzdHomeNativeAd(
                      key: Key('slot-home'),
                      slotId: 'home',
                    ),
                  const PzdHomeNativeAd(
                    key: Key('slot-secondary'),
                    slotId: 'secondary',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await _pumpSlot(tester);
    expect(sdk.nativeLoads, 2);
    expect(sdk.natives, hasLength(2));
    expect(identical(sdk.natives[0], sdk.natives[1]), isFalse);
    expect(find.byKey(const Key('fake-native-ad-0')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad-1')), findsOneWidget);
    expect(find.byKey(const Key('native-ad-container-home')), findsOneWidget);
    expect(
      find.byKey(const Key('native-ad-container-secondary')),
      findsOneWidget,
    );

    showHome.value = false;
    await tester.pump();
    await tester.pump();
    // Native loads are concurrent, so SDK completion order is not a stable
    // proxy for slot ownership. Assert the ownership invariant through the
    // surviving rendered view: exactly one handle is disposed, and the only
    // undisposed handle is the one still mounted in the secondary slot.
    expect(sdk.natives.where((native) => native.disposals == 1), hasLength(1));
    expect(sdk.natives.where((native) => native.disposals == 0), hasLength(1));
    final survivingIndex = sdk.natives.indexWhere(
      (native) => native.disposals == 0,
    );
    expect(
      find.byKey(Key('fake-native-ad-$survivingIndex')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('native-ad-container-secondary')), findsOneWidget);
    expect(find.byKey(const Key('native-ad-container-home')), findsNothing);
  });

  testWidgets('loading, loaded and fallback keep the same container height', (
    tester,
  ) async {
    final sdk = _Sdk()..gate = Completer<void>();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    final loadingHeight = _containerHeight(tester);
    expect(loadingHeight, pzdHomeNativeAdHeight);

    sdk.gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(_containerHeight(tester), loadingHeight);

    sdk.fill = false;
    sdk.gate = Completer<void>();
    _invalidateKeepingHomeNative(manager);
    await tester.pump();
    sdk.gate!.complete();
    await tester.pump();
    await tester.pump();
    await _finishCrossfade(tester);
    expect(find.byKey(const Key('native-ad-fallback-home')), findsOneWidget);
    expect(_containerHeight(tester), loadingHeight);
  });

  testWidgets('consent denial never requests a native ad', (tester) async {
    final sdk = _Sdk()..consent = false;
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    expect(sdk.initializations, 0);
    expect(sdk.nativeLoads, 0);
    expect(find.byKey(const Key('fake-native-ad-0')), findsNothing);
    expect(
      tester.getSize(find.byKey(const Key('home-native-collapsed'))).height,
      PzdHomeNativeAd.collapsedGap,
    );
  });

  testWidgets('disposing Home releases the native ad', (tester) async {
    final sdk = _Sdk();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await _pumpSlot(tester);
    final native = sdk.lastNative!;
    await tester.pumpWidget(const SizedBox.shrink());
    expect(native.disposals, 1);
  });

  testWidgets('reduced motion keeps a static skeleton without shimmer ticks', (
    tester,
  ) async {
    final sdk = _Sdk()..gate = Completer<void>();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _app(manager),
      ),
    );
    await _pumpSlot(tester);
    expect(find.byKey(const Key('native-ad-skeleton-home')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('native-ad-skeleton-home')), findsOneWidget);
    sdk.gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('home-native-ad')), findsOneWidget);
  });

  test('Home source uses native placement and native factories', () {
    final root = Directory.current.path.endsWith('apps/mobile')
        ? Directory.current
        : Directory('apps/mobile');
    final home = File('${root.path}/lib/tournament/tournament_uat_app.dart')
        .readAsStringSync();
    expect(home, contains('PzdHomeNativeAd'));
    expect(home.contains('home-adaptive-banner'), isFalse);
    expect(home.contains('PzdAdPlacement.homeBanner'), isFalse);
    final ios = File('${root.path}/ios/Runner/PzdHomeNativeAdFactory.swift')
        .readAsStringSync();
    final android = File(
      '${root.path}/android/app/src/main/kotlin/app/puzzleduel/puzzle_duel_mobile/PzdHomeNativeAdFactory.kt',
    ).readAsStringSync();
    final layout = File(
      '${root.path}/android/app/src/main/res/layout/pzd_home_native_ad.xml',
    ).readAsStringSync();
    expect(ios, contains('_ nativeAd: GoogleMobileAds.NativeAd'));
    expect(ios, contains('GoogleMobileAds.NativeAdView'));
    expect(ios, contains('GoogleMobileAds.MediaView'));
    expect(ios, isNot(contains('GADNativeAd')));
    expect(ios, isNot(contains('GADMediaView')));
    expect(android, contains('NativeAdView'));
    expect(layout, contains('ad_media'));
    expect(layout, contains('ad_attribution'));
    final practice = File('${root.path}/lib/tournament/practice_flow.dart')
        .readAsStringSync();
    expect(practice, contains('_recordPracticeAdCompletion'));
    expect(
      practice.indexOf('_recordPracticeAdCompletion'),
      lessThan(practice.lastIndexOf('_recordPracticeAdCompletion')),
    );
  });
}
