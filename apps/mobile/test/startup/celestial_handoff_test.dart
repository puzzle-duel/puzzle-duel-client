import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/tournament/league_player_row.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

void main() {
  setUp(() {
    CelestialFusionSplashGate.instance.reset();
    HomePresentationGate.instance.reset();
  });

  testWidgets('splash handoff waits for the 2000 ms minimum', (tester) async {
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
    await tester.pump(const Duration(milliseconds: 1500));
    expect(finished, isFalse);
    await tester.pump(const Duration(milliseconds: 600));
    await future;
    expect(finished, isTrue);
  });

  testWidgets('cloud cover uses the celestial texture and reverse open', (
    tester,
  ) async {
    var covered = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CelestialCloudCoverApp(
          splash: const CelestialFusionSplash(holdCompleted: true),
          reduceMotion: false,
          onCovered: () => covered = true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    expect(
      midnightVioletCloudscapeAsset,
      'assets/branding/midnight_violet_cloudscape.png',
    );
    await tester.pump(
      CelestialCloudFlow.travel + const Duration(milliseconds: 50),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();
    expect(covered, isTrue);
  });

  testWidgets('reduced motion cloud cover finishes on the short path', (
    tester,
  ) async {
    var covered = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CelestialCloudCoverApp(
          splash: const CelestialFusionSplash(
            reduceMotion: true,
            holdCompleted: true,
          ),
          reduceMotion: true,
          onCovered: () => covered = true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(
      CelestialCloudFlow.reducedTravel + const Duration(milliseconds: 50),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pump();
    expect(covered, isTrue);
  });

  testWidgets('cloud open reverses the same cover motion', (tester) async {
    HomePresentationGate.instance.prepare();
    HomePresentationGate.instance.markReady();
    await tester.pumpWidget(
      const MaterialApp(
        home: CelestialCloudRevealApp(
          reduceMotion: false,
          child: SizedBox.expand(key: Key('home-under-clouds')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('celestial-cloud-flow')), findsOneWidget);
    await tester.pump(
      CelestialCloudFlow.travel + const Duration(milliseconds: 50),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('celestial-cloud-flow')), findsNothing);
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
  });
}
