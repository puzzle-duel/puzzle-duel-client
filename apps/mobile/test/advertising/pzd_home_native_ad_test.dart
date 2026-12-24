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
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

import '../progression/load_material_fonts.dart';

class _Native implements PzdNativeHandle {
  int disposals = 0;
  @override
  double get height => 312;
  @override
  Widget view() => const ColoredBox(
    key: Key('fake-native-ad'),
    color: GameTokens.surface,
    child: Padding(
      padding: EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          SizedBox(height: 8),
          Expanded(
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
          SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: ColoredBox(color: GameTokens.accent),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Puzzle Duel',
                  style: TextStyle(
                    color: GameTokens.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Roboto',
                  ),
                ),
              ),
              DecoratedBox(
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
  int initializations = 0;
  int nativeLoads = 0;
  int impressions = 0;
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
    if (!fill) return null;
    onImpression();
    impressions++;
    return lastNative = _Native();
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

Widget _app(PzdAdManager manager, {Locale locale = const Locale('tr')}) =>
    MaterialApp(
      home: PzdAdScope(
        manager: manager,
        child: TournamentLocale(
          locale: locale,
          child: const Scaffold(
            backgroundColor: GameTokens.bgDeep,
            body: Padding(
              padding: EdgeInsets.all(20),
              child: RepaintBoundary(
                key: Key('home-native-capture'),
                child: PzdHomeNativeAd(),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadMaterialFontsForGoldens);

  testWidgets('Home native slot initializes consent then shows one card', (
    tester,
  ) async {
    final sdk = _Sdk();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(sdk.initializations, 1);
    expect(sdk.nativeLoads, 1);
    expect(sdk.impressions, 1);
    expect(find.byKey(const Key('home-native-ad')), findsOneWidget);
    expect(find.byKey(const Key('fake-native-ad')), findsOneWidget);
    expect(find.text('Reklam'), findsWidgets);
    expect(find.byKey(const Key('home-adaptive-banner')), findsNothing);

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
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  });

  testWidgets('no-fill leaves no permanent Home ad area', (tester) async {
    final sdk = _Sdk()..fill = false;
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(sdk.nativeLoads, 1);
    expect(find.byKey(const Key('home-native-ad')), findsNothing);
    expect(find.byKey(const Key('fake-native-ad')), findsNothing);
    expect(
      tester.getSize(find.byKey(const Key('home-native-collapsed'))).height,
      PzdHomeNativeAd.collapsedGap,
    );
  });

  testWidgets('consent denial never requests a native ad', (tester) async {
    final sdk = _Sdk()..consent = false;
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(sdk.initializations, 0);
    expect(sdk.nativeLoads, 0);
    expect(find.byKey(const Key('fake-native-ad')), findsNothing);
  });

  testWidgets('disposing Home releases the native ad', (tester) async {
    final sdk = _Sdk();
    final manager = _manager(sdk);
    addTearDown(manager.dispose);
    await tester.pumpWidget(_app(manager));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    final native = sdk.lastNative!;
    await tester.pumpWidget(const SizedBox.shrink());
    expect(native.disposals, 1);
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
