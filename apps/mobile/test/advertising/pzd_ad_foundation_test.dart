import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_configuration.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_frequency_controller.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

String _id(int i) => i.toRadixString(16).padLeft(64, '0');

Future<void> _complete(
  PzdAdFrequencyController controller,
  int first,
  int last,
) async {
  for (var i = first; i <= last; i++) {
    expect(await controller.recordCompletion(_id(i)), i);
  }
}

void main() {
  group('environment isolation', () {
    PzdAdConfiguration config(
      PzdAdPlatform platform, {
      String env = '',
      String diagnostics = '',
      String staging = '',
      String appEnv = '',
      bool debug = false,
      bool automated = false,
      bool enabled = true,
    }) => PzdAdConfiguration.resolve(
      platform: platform,
      runtimeEnvironment: env,
      diagnosticEnvironment: diagnostics,
      stagingBaseUrl: staging,
      isDebug: debug,
      isAutomatedTest: automated,
      testAdsEnabled: enabled,
      appEnvironment: appEnv,
    );

    for (final platform in [PzdAdPlatform.ios, PzdAdPlatform.android]) {
      test('${platform.name}: debug and release staging only demo IDs', () {
        for (final c in [
          config(platform, debug: true),
          config(platform, env: 'staging'),
          config(platform, diagnostics: 'staging'),
          config(platform, env: 'production', staging: 'https://example.test'),
        ]) {
          expect(c.environment, PzdAdEnvironment.testOnly);
          for (final placement in PzdAdPlacement.values) {
            expect(
              c.unitId(placement),
              startsWith('ca-app-pub-3940256099942544/'),
            );
          }
        }
      });

      test(
        '${platform.name}: unknown, production and automated tests disabled',
        () {
          for (final c in [
            config(platform),
            config(platform, env: 'production'),
            config(platform, env: 'unexpected', debug: true),
            config(platform, env: 'staging', automated: true),
            config(platform, env: 'staging', enabled: false),
          ]) {
            for (final placement in PzdAdPlacement.values) {
              expect(c.unitId(placement), isNull);
              expect(
                c.permittedUnitId(
                  placement,
                  masterEnabled: true,
                  placementEnabled: true,
                  consentAllowsRequests: true,
                  hasAdFreeEntitlement: false,
                  foreground: true,
                ),
                isNull,
              );
            }
          }
        },
      );
    }

    test('unsupported platforms never get an ad ID', () {
      expect(
        config(
          PzdAdPlatform.unsupported,
          debug: true,
        ).unitId(PzdAdPlacement.homeBanner),
        isNull,
      );
    });

    test('iOS staging flavor is test-only in debug, profile and release', () {
      for (final debug in [true, false]) {
        final c = config(PzdAdPlatform.ios, appEnv: 'staging', debug: debug);
        expect(c.environment, PzdAdEnvironment.testOnly);
        for (final placement in PzdAdPlacement.values) {
          final unitId = c.unitId(placement);
          expect(unitId, startsWith('${PzdAdConfiguration.testPublisher}/'));
          expect(
            unitId,
            isNot(startsWith('${PzdAdConfiguration.productionPublisher}/')),
          );
        }
      }
    });

    test('iOS production flavor never falls back to production unit IDs', () {
      final c = config(PzdAdPlatform.ios, appEnv: 'production');
      expect(c.environment, PzdAdEnvironment.disabled);
      for (final placement in PzdAdPlacement.values) {
        expect(c.unitId(placement), isNull);
        expect(
          c.permittedUnitId(
            placement,
            masterEnabled: true,
            placementEnabled: true,
            consentAllowsRequests: true,
            hasAdFreeEntitlement: false,
            foreground: true,
          ),
          isNull,
        );
      }
      expect(
        PzdAdConfiguration.productionIosAppId,
        'ca-app-pub-2182941611607413~3570781475',
      );
      expect(
        PzdAdConfiguration.stagingIosAppId,
        'ca-app-pub-3940256099942544~1458002511',
      );
      expect(
        PzdAdConfiguration.productionIosUnits[PzdAdPlacement.homeBanner],
        'ca-app-pub-2182941611607413/4444879449',
      );
      expect(
        PzdAdConfiguration.productionIosUnits[PzdAdPlacement.gameInterstitial],
        'ca-app-pub-2182941611607413/8555194046',
      );
      expect(
        PzdAdConfiguration.productionIosUnits[PzdAdPlacement.homeNative],
        'ca-app-pub-2182941611607413/2790609310',
      );
      expect(
        PzdAdConfiguration.productionAndroidAppId,
        'ca-app-pub-2182941611607413~9118621627',
      );
      expect(
        PzdAdConfiguration.productionAndroidUnits[PzdAdPlacement.homeNative],
        'ca-app-pub-2182941611607413/8771216817',
      );
    });

    test('exact demo IDs and individual/master/consent gates', () {
      final ios = config(PzdAdPlatform.ios, env: 'staging');
      final android = config(PzdAdPlatform.android, env: 'staging');
      expect(ios.unitId(PzdAdPlacement.homeBanner), endsWith('/2435281174'));
      expect(ios.unitId(PzdAdPlacement.homeNative), endsWith('/3986624511'));
      expect(
        ios.unitId(PzdAdPlacement.homeNative),
        'ca-app-pub-3940256099942544/3986624511',
      );
      expect(
        ios.unitId(PzdAdPlacement.leaderboardBanner),
        endsWith('/2435281174'),
      );
      expect(
        ios.unitId(PzdAdPlacement.tournamentResultsBanner),
        endsWith('/2435281174'),
      );
      expect(
        ios.unitId(PzdAdPlacement.practiceSelection),
        endsWith('/2934735716'),
      );
      expect(
        ios.unitId(PzdAdPlacement.gameInterstitial),
        endsWith('/4411468910'),
      );
      expect(
        android.unitId(PzdAdPlacement.homeBanner),
        endsWith('/9214589741'),
      );
      expect(
        android.unitId(PzdAdPlacement.homeNative),
        'ca-app-pub-3940256099942544/2247696110',
      );
      expect(
        android.unitId(PzdAdPlacement.leaderboardBanner),
        endsWith('/9214589741'),
      );
      expect(
        android.unitId(PzdAdPlacement.tournamentResultsBanner),
        endsWith('/9214589741'),
      );
      expect(
        android.unitId(PzdAdPlacement.practiceSelection),
        endsWith('/6300978111'),
      );
      expect(
        android.unitId(PzdAdPlacement.gameInterstitial),
        endsWith('/1033173712'),
      );
      for (var disabled = 0; disabled < 5; disabled++) {
        expect(
          ios.permittedUnitId(
            PzdAdPlacement.homeBanner,
            masterEnabled: disabled != 0,
            placementEnabled: disabled != 1,
            consentAllowsRequests: disabled != 2,
            hasAdFreeEntitlement: disabled == 3,
            foreground: disabled != 4,
          ),
          isNull,
        );
      }
    });
  });

  group('persistent 10 / 8 / 6 frequency', () {
    test('first nine exempt; successful sequence 10, 18, 24, 30, 36', () async {
      final controller = PzdAdFrequencyController(MemoryKvStore());
      var first = 1;
      for (final threshold in [10, 18, 24, 30, 36]) {
        for (var i = first; i <= threshold; i++) {
          expect(await controller.recordCompletion(_id(i)), i);
          expect((await controller.snapshot())!.eligible, i == threshold);
        }
        expect(await controller.reservePresentation(threshold), isTrue);
        expect(await controller.reservePresentation(threshold), isFalse);
        expect(await controller.confirmPresentation(threshold), isTrue);
        expect(await controller.confirmPresentation(threshold), isFalse);
        expect((await controller.snapshot())!.eligible, isFalse);
        expect(
          (await controller.snapshot())!.nextEligible,
          threshold + (threshold == 10 ? 8 : 6),
        );
        first = threshold + 1;
      }
    });

    test(
      'no-fill preserves eligibility and anchors next gap on actual show',
      () async {
        final controller = PzdAdFrequencyController(MemoryKvStore());
        await _complete(controller, 1, 10);
        expect((await controller.snapshot())!.eligible, isTrue);
        await _complete(controller, 11, 11);
        expect(await controller.reservePresentation(10), isFalse);
        expect(await controller.reservePresentation(11), isTrue);
        expect(await controller.confirmPresentation(11), isTrue);
        expect((await controller.snapshot())!.nextEligible, 19);
        await _complete(controller, 12, 19);
        expect(await controller.reservePresentation(19), isTrue);
        expect(await controller.confirmPresentation(19), isTrue);
        expect((await controller.snapshot())!.nextEligible, 25);
      },
    );

    test('failed show cannot retry until another unique completion', () async {
      final controller = PzdAdFrequencyController(MemoryKvStore());
      await _complete(controller, 1, 10);
      expect(await controller.reservePresentation(10), isTrue);
      expect(await controller.failPresentation(10), isTrue);
      expect(await controller.confirmPresentation(10), isFalse);
      expect(await controller.reservePresentation(10), isFalse);
      expect((await controller.snapshot())!.stage, 0);
      await _complete(controller, 11, 11);
      expect(await controller.reservePresentation(11), isTrue);
    });

    test('restart restores counter and ignores duplicate events', () async {
      final store = MemoryKvStore();
      final controller = PzdAdFrequencyController(store);
      await _complete(controller, 1, 10);
      expect(await controller.reservePresentation(10), isTrue);
      expect(await controller.confirmPresentation(10), isTrue);
      final restored = PzdAdFrequencyController(store);
      expect(await restored.recordCompletion(_id(10)), isNull);
      expect((await restored.snapshot())!.completedGames, 10);
      expect((await restored.snapshot())!.nextEligible, 18);
    });

    test(
      'ambiguous process death defers retry without inventing success',
      () async {
        final store = MemoryKvStore();
        final controller = PzdAdFrequencyController(store);
        await _complete(controller, 1, 10);
        expect(await controller.reservePresentation(10), isTrue);
        final restored = PzdAdFrequencyController(store);
        final state = (await restored.snapshot())!;
        expect(state.stage, 0);
        expect(state.nextEligible, 18);
        expect(await restored.reservePresentation(10), isFalse);
        await _complete(restored, 11, 18);
        expect(await restored.reservePresentation(18), isTrue);
      },
    );

    test('concurrent duplicate completions are serialized', () async {
      final controller = PzdAdFrequencyController(MemoryKvStore());
      final results = await Future.wait(
        List.generate(20, (_) => controller.recordCompletion(_id(1))),
      );
      expect(results.whereType<int>().toList(), [1]);
      expect((await controller.snapshot())!.completedGames, 1);
    });

    test(
      'corrupt or future schema remains unchanged and fails closed',
      () async {
        for (final raw in ['invalid json', '{"version":99}']) {
          final store = MemoryKvStore({PzdAdFrequencyController.fileName: raw});
          final controller = PzdAdFrequencyController(store);
          expect(await controller.snapshot(), isNull);
          expect(await controller.recordCompletion(_id(1)), isNull);
          expect(await controller.reservePresentation(10), isFalse);
          expect(await store.read(PzdAdFrequencyController.fileName), raw);
        }
      },
    );
  });
}
