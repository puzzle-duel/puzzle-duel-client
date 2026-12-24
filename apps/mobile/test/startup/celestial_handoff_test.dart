import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/tournament/league_player_row.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

Future<void> _pumpCloudTravel(
  WidgetTester tester, {
  required Duration travel,
}) async {
  await tester.runAsync(() => CelestialCloudTextures.instance.ensureLoaded());
  await tester.pump();
  await tester.pump(travel + const Duration(milliseconds: 50));
  await tester.pump();
}

void main() {
  setUp(() {
    CelestialFusionSplashGate.instance.reset();
    HomePresentationGate.instance.reset();
    CelestialStartupController.instance.reset();
    CelestialCloudTextures.instance.reset();
  });

  testWidgets('splash handoff waits for the 1500 ms minimum', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: CelestialFusionSplash(reduceMotion: true)),
    );
    await tester.pump();
    var finished = false;
    final future = CelestialFusionSplashGate.instance.finishForHandoff().then((
      _,
    ) {
      finished = true;
    });
    await tester.pump(const Duration(milliseconds: 1000));
    expect(finished, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    await future;
    expect(finished, isTrue);
    expect(CelestialFusionSplash.minimumDisplay.inMilliseconds, 1500);
    expect(CelestialFusionSplash.targetDuration.inMilliseconds, 1100);
    expect(CelestialFusionSplash.logoHold.inMilliseconds, 400);
  });

  testWidgets('slow network does not extend the 1500 ms logo window', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CelestialFusionSplash(reduceMotion: true)),
    );
    await tester.pump();
    var networkDone = false;
    final network = Future<void>.delayed(const Duration(seconds: 5), () {
      networkDone = true;
    });
    final handoff = CelestialFusionSplashGate.instance.finishForHandoff();
    await tester.pump(const Duration(milliseconds: 1500));
    await handoff;
    expect(networkDone, isFalse);
    await tester.pump(const Duration(seconds: 5));
    await network;
    expect(networkDone, isTrue);
  });

  testWidgets('fast network still holds splash for 1500 ms', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: CelestialFusionSplash(reduceMotion: true)),
    );
    await tester.pump();
    var networkDone = false;
    final network = Future<void>.value().then((_) {
      networkDone = true;
    });
    final handoff = CelestialFusionSplashGate.instance.finishForHandoff();
    await network;
    expect(networkDone, isTrue);
    await tester.pump(const Duration(milliseconds: 1000));
    var finished = false;
    unawaited(handoff.then((_) => finished = true));
    await tester.pump();
    expect(finished, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    await handoff;
    expect(finished, isTrue);
  });

  testWidgets(
    'persistent host keeps one cloud overlay across close hold open',
    (tester) async {
      await tester.pumpWidget(const CelestialStartupHost());
      await tester.pump();
      expect(find.byKey(const Key('celestial-fusion-splash')), findsOneWidget);

      final close = CelestialStartupController.instance.closeClouds(
        reduceMotion: false,
      );
      await tester.pump();
      expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
      await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
      await close;
      expect(CelestialStartupController.instance.covered, isTrue);
      expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
      expect(find.byKey(const Key('celestial-fusion-splash')), findsOneWidget);

      HomePresentationGate.instance.prepare();
      CelestialStartupController.instance.mountHome(
        const SizedBox.expand(key: Key('home-under-clouds')),
      );
      await tester.pump();
      expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
      expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
      expect(find.byKey(const Key('celestial-fusion-splash')), findsNothing);

      HomePresentationGate.instance.markReady();
      final open = CelestialStartupController.instance.openClouds();
      await tester.pump();
      expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
      await tester.pump(
        CelestialCloudFlow.travel + const Duration(milliseconds: 50),
      );
      await tester.pump();
      await open;
      expect(find.byKey(const Key('celestial-cloud-flow')), findsNothing);
      expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
    },
  );

  testWidgets('texture decode delay keeps splash until clouds can paint', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    expect(find.byKey(const Key('celestial-fusion-splash')), findsOneWidget);
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    expect(CelestialStartupController.instance.covered, isFalse);
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;
    expect(CelestialCloudTextures.instance.ready, isTrue);
    expect(CelestialStartupController.instance.covered, isTrue);
  });

  testWidgets('reduced motion cloud cover finishes on the short path', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: true,
    );
    await tester.pump();
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.reducedTravel);
    await close;
    expect(CelestialStartupController.instance.covered, isTrue);
  });

  testWidgets('cloud open reverses the same cover motion', (tester) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;

    CelestialStartupController.instance.mountHome(
      const SizedBox.expand(key: Key('home-under-clouds')),
    );
    await tester.pump();
    final open = CelestialStartupController.instance.openClouds();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
    await tester.pump(
      CelestialCloudFlow.travel + const Duration(milliseconds: 50),
    );
    await tester.pump();
    await open;
    expect(find.byKey(const Key('celestial-cloud-flow')), findsNothing);
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
  });

  testWidgets('home stays covered until the presentation gate is ready', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;

    final present = presentHomeBehindClouds(
      const SizedBox.expand(key: Key('home-under-clouds')),
    );
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    expect(CelestialStartupController.instance.revealed, isFalse);
    HomePresentationGate.instance.markReady();
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await present;
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
  });

  testWidgets('league row uses backend zone and hides Sen/level chip', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: LeaguePlayerRow(
            copy: TournamentCopy(const Locale('tr')),
            zone: 'promote',
            row: const {
              'rank': 2,
              'score': 88,
              'self': true,
              'nickname': 'Ada',
              'level': 7,
              'zone': 'promote',
            },
          ),
        ),
      ),
    );
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Sen'), findsNothing);
    expect(find.text('Terfi bölgesi'), findsNothing);
    expect(find.byKey(const Key('league-zone-promote')), findsOneWidget);
    expect(find.text('Sv 7'), findsNothing);
    final name = tester.widget<Text>(find.text('Ada'));
    expect(name.style?.color, LeaguePlayerRow.selfName);
    expect(name.style?.fontWeight, FontWeight.w800);
    final row = tester.widget<Container>(
      find.byKey(const Key('league-player-row')),
    );
    final decoration = row.decoration! as BoxDecoration;
    expect(decoration.border, isA<Border>());
    expect(
      (decoration.border! as Border).top.color,
      LeaguePlayerRow.promoteAccent,
    );
    expect(find.byType(IntrinsicHeight), findsNothing);
  });

  testWidgets('league row keeps long nickname and score unclipped', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: LeaguePlayerRow(
            copy: TournamentCopy(const Locale('tr')),
            zone: 'relegate',
            row: const {
              'rank': 18,
              'score': 12880,
              'self': false,
              'nickname': 'VeryLongTournamentNicknameThatMustEllipsize',
              'zone': 'relegate',
            },
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('12880'), findsOneWidget);
    expect(find.byKey(const Key('league-zone-relegate')), findsOneWidget);
    final name = tester.widget<Text>(
      find.text('VeryLongTournamentNicknameThatMustEllipsize'),
    );
    expect(name.overflow, TextOverflow.ellipsis);
    expect(name.maxLines, 1);
  });

  testWidgets('summit styling uses real rank rather than list index', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: LeaguePlayerRow(
            copy: TournamentCopy(const Locale('tr')),
            summit: true,
            row: const {
              'rank': 1,
              'score': 120,
              'self': false,
              'nickname': 'Zed',
            },
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('summit-rank-gold')), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    final row = tester.widget<Container>(
      find.byKey(const Key('league-player-row')),
    );
    final decoration = row.decoration! as BoxDecoration;
    expect((decoration.border! as Border).top.color, const Color(0xFFFFCF70));
  });

  testWidgets('one cloud overlay stays mounted from close through open', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    expect(find.byType(CelestialCloudFlow), findsOneWidget);
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;
    expect(find.byType(CelestialCloudFlow), findsOneWidget);

    CelestialStartupController.instance.mountHome(
      const SizedBox.expand(key: Key('home-under-clouds')),
    );
    await tester.pump();
    expect(find.byType(CelestialCloudFlow), findsOneWidget);
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);

    final open = CelestialStartupController.instance.openClouds();
    await tester.pump();
    expect(find.byType(CelestialCloudFlow), findsOneWidget);
    await tester.pump(
      CelestialCloudFlow.travel + const Duration(milliseconds: 50),
    );
    await tester.pump();
    await open;
    expect(find.byType(CelestialCloudFlow), findsNothing);
    expect(CelestialStartupController.instance.revealed, isTrue);
  });

  testWidgets('home swap stays hidden until clouds open after readiness', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;

    final present = presentHomeBehindClouds(
      const ColoredBox(
        key: Key('home-under-clouds'),
        color: Color(0xFFFF00B4),
        child: SizedBox.expand(),
      ),
    );
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    expect(CelestialStartupController.instance.revealed, isFalse);
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
    HomePresentationGate.instance.markReady();
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await present;
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
    expect(find.byKey(const Key('celestial-cloud-flow')), findsNothing);
  });

  testWidgets('error surface stays covered until the reverse open finishes', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;

    CelestialStartupController.instance.mountHome(
      const SizedBox.expand(key: Key('startup-error-under-clouds')),
    );
    await tester.pump();
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    expect(find.byKey(const Key('startup-error-under-clouds')), findsOneWidget);

    final open = CelestialStartupController.instance.openClouds();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    await tester.pump(
      CelestialCloudFlow.travel + const Duration(milliseconds: 50),
    );
    await tester.pump();
    await open;
    expect(find.byKey(const Key('startup-error-under-clouds')), findsOneWidget);
    expect(find.byKey(const Key('celestial-cloud-flow')), findsNothing);
  });

  testWidgets('presentation timeout fail-opens instead of holding clouds', (
    tester,
  ) async {
    HomePresentationGate.instance.prepare();
    var ready = false;
    final waiting = HomePresentationGate.instance
        .waitUntilReady(timeout: const Duration(milliseconds: 40))
        .then((_) => ready = true);
    await tester.pump(const Duration(milliseconds: 80));
    await waiting;
    expect(ready, isTrue);
  });

  testWidgets('resume after reveal does not restart the cloud handoff', (
    tester,
  ) async {
    await tester.pumpWidget(const CelestialStartupHost());
    await tester.pump();
    final close = CelestialStartupController.instance.closeClouds(
      reduceMotion: false,
    );
    await tester.pump();
    await _pumpCloudTravel(tester, travel: CelestialCloudFlow.travel);
    await close;
    CelestialStartupController.instance.mountHome(
      const SizedBox.expand(key: Key('home-under-clouds')),
    );
    await tester.pump();
    final open = CelestialStartupController.instance.openClouds();
    await tester.pump();
    await tester.pump(
      CelestialCloudFlow.travel + const Duration(milliseconds: 50),
    );
    await tester.pump();
    await open;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(CelestialStartupController.instance.revealed, isTrue);
    expect(CelestialStartupController.instance.cloudsVisible, isFalse);
    expect(find.byKey(const Key('celestial-cloud-flow')), findsNothing);
    expect(find.byKey(const Key('home-under-clouds')), findsOneWidget);
    expect(find.byKey(const Key('celestial-fusion-splash')), findsNothing);
  });
}
