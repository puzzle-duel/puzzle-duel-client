import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_completion_recovery.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_configuration.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_frequency_controller.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_manager.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_sdk.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:material_ui/material_ui.dart';

class _Interstitial implements PzdInterstitialHandle {
  int shows = 0;
  @override
  Future<void> show({required VoidCallback onShown}) async {
    shows++;
    onShown();
  }

  @override
  void dispose() {}
}

class _Sdk implements PzdAdSdk {
  int interstitialLoads = 0;
  _Interstitial? last;

  @override
  Future<bool> gatherConsent(bool Function() safeToPresent) async =>
      safeToPresent();

  @override
  Future<bool> privacyOptionsRequired() async => false;

  @override
  Future<bool> showPrivacyOptions() async => true;

  @override
  Future<void> initialize() async {}

  @override
  Future<PzdBannerHandle?> loadBanner({
    required String unitId,
    required int width,
    required bool rectangle,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async => null;

  @override
  Future<PzdInterstitialHandle?> loadInterstitial(String unitId) async {
    interstitialLoads++;
    return last = _Interstitial();
  }

  @override
  Future<PzdNativeHandle?> loadNative({
    required String unitId,
    required String attributionLabel,
    required VoidCallback onImpression,
    required bool Function() canLoad,
  }) async => null;
}

Future<void> _flush() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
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
  test(
    'guest and verified practice identities share one installation ledger',
    () async {
      final store = MemoryKvStore();
      final ledger = PzdAdFrequencyController(store);
      const guest = 'guest_00000000-0000-4000-8000-000000000001';
      const verified = 'verified_apple_player';
      for (var i = 1; i <= 5; i++) {
        expect(
          await ledger.recordCompletion(
            adCompletionDigest('practice', '$guest:practice-$i'),
          ),
          i,
        );
      }
      for (var i = 6; i <= 10; i++) {
        expect(
          await ledger.recordCompletion(
            adCompletionDigest('practice', '$verified:practice-$i'),
          ),
          i,
        );
      }
      expect((await ledger.snapshot())!.completedGames, 10);
      expect((await ledger.snapshot())!.eligible, isTrue);
      final restored = PzdAdFrequencyController(store);
      expect((await restored.snapshot())!.completedGames, 10);
      expect(
        await restored.recordCompletion(
          adCompletionDigest('practice', '$guest:practice-1'),
        ),
        isNull,
      );
    },
  );

  test(
    'tenth unique completion presents once and restart keeps cadence',
    () async {
      final store = MemoryKvStore();
      final ledger = PzdAdFrequencyController(store);
      for (var i = 1; i <= 10; i++) {
        await ledger.recordCompletion(i.toRadixString(16).padLeft(64, '0'));
      }
      final sdk = _Sdk();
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
      expect(sdk.last!.shows, 1);
      expect(navigations, 1);
      expect((await ledger.snapshot())!.nextEligible, 18);

      final restored = PzdAdFrequencyController(store);
      final sdk2 = _Sdk();
      final manager2 = _manager(sdk2, restored);
      addTearDown(manager2.dispose);
      await manager2.initializeIfSafe(() => true);
      await _flush();
      var again = 0;
      await manager2.continueAfterResult(
        boundary: 10,
        stillCurrent: () => true,
        action: () => again++,
      );
      expect(sdk2.last?.shows ?? 0, 0);
      expect(again, 1);
      expect((await restored.snapshot())!.nextEligible, 18);
    },
  );

  test('production resolver never returns Home native production IDs', () {
    final production = PzdAdConfiguration.resolve(
      platform: PzdAdPlatform.ios,
      runtimeEnvironment: 'production',
      diagnosticEnvironment: '',
      stagingBaseUrl: '',
      isDebug: false,
      isAutomatedTest: false,
      testAdsEnabled: true,
      appEnvironment: 'production',
    );
    expect(production.unitId(PzdAdPlacement.homeNative), isNull);
    final staging = PzdAdConfiguration.resolve(
      platform: PzdAdPlatform.android,
      runtimeEnvironment: 'staging',
      diagnosticEnvironment: 'staging',
      stagingBaseUrl: 'https://84-13-66-211.sslip.io',
      isDebug: false,
      isAutomatedTest: false,
      testAdsEnabled: true,
    );
    expect(
      staging.unitId(PzdAdPlacement.homeNative),
      'ca-app-pub-3940256099942544/2247696110',
    );
    expect(
      staging.unitId(PzdAdPlacement.homeNative),
      isNot(
        PzdAdConfiguration.productionAndroidUnits[PzdAdPlacement.homeNative],
      ),
    );
  });
}
