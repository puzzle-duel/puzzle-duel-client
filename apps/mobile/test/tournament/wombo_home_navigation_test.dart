import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_calendar.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

class _HomeApi extends UatApi {
  _HomeApi() : super(baseUrl: 'http://127.0.0.1:9', bearer: 'Bearer test');

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
  }

  @override
  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) async {
    sessionSecretOverride;
    return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
  }
}

Future<void> _pumpHome(
  WidgetTester tester,
  Directory directory, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    TournamentUatApp(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1:9',
        bearer: 'Bearer test',
        playerLabel: 'Player A',
      ),
      api: _HomeApi(),
      stateDirectory: directory,
      haptics: const SilentTournamentHaptics(),
    ),
  );
  await tester.pump();
  for (var i = 0; i < 40; i++) {
    if (find.byKey(const Key('practice')).evaluate().isNotEmpty) break;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(find.byKey(const Key('practice')), findsOneWidget);
}

void main() {
  test('copy exposes four home mode labels', () {
    const copy = TournamentCopy(Locale('tr'));
    expect(copy.tournamentMode, 'Turnuva');
    expect(copy.womboCombo, 'Wombo Combo');
    expect(copy.practice, 'Pratik Yap');
    expect(copy.leagueRanking, 'Lig / Sıralama');
    expect(copy.womboComboNew, 'YENİ MOD');
    expect(copy.womboComboBlurb, contains('8×8'));
    expect(copy.womboComboXpAwarded(20), '+20 XP');
  });

  testWidgets('home shows four equal mode cards and the native ad slot', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd-wombo-home');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    await _pumpHome(tester, directory);
    expect(find.byKey(const Key('tournament')), findsOneWidget);
    expect(find.byKey(const Key('wombo-combo')), findsOneWidget);
    expect(find.byKey(const Key('practice')), findsOneWidget);
    expect(find.byKey(const Key('leaderboard')), findsOneWidget);
    expect(find.byKey(const Key('home-native-collapsed')), findsOneWidget);
    expect(find.text('NEW MODE'), findsOneWidget);
    expect(find.textContaining('8×8'), findsWidgets);

    final tournament = tester.getSize(find.byKey(const Key('tournament')));
    final wombo = tester.getSize(find.byKey(const Key('wombo-combo')));
    final practice = tester.getSize(find.byKey(const Key('practice')));
    final league = tester.getSize(find.byKey(const Key('leaderboard')));
    expect(tournament, wombo);
    expect(practice, league);
    expect(tournament.height, practice.height);
  });

  testWidgets('compact weekly calendar keeps seven days in one row', (
    tester,
  ) async {
    final overview = WeeklyTournamentOverview.tryParse({
      'weekStartUtc': '2026-11-23',
      'weekEndUtc': '2026-11-29',
      'serverNowMs': 1,
      'currentTournamentDate': '2026-11-28',
      'completedDayCount': 4,
      'playablePastDayCount': 2,
      'accountScoped': true,
      'days': [
        for (final entry in [
          ('2026-11-23', 'AVAILABLE_PAST', false),
          ('2026-11-24', 'AVAILABLE_PAST', false),
          ('2026-11-25', 'COMPLETED', false),
          ('2026-11-26', 'COMPLETED', false),
          ('2026-11-27', 'COMPLETED', false),
          ('2026-11-28', 'AVAILABLE_TODAY', true),
          ('2026-11-29', 'LOCKED_FUTURE', false),
        ])
          {
            'date': entry.$1,
            'status': entry.$2,
            'isToday': entry.$3,
            'canStart':
                entry.$2 == 'AVAILABLE_PAST' || entry.$2 == 'AVAILABLE_TODAY',
            'canResume': false,
            'canViewResults': entry.$2 == 'COMPLETED',
            'completedBoardCount': entry.$2 == 'COMPLETED' ? 6 : 0,
            'totalBoardCount': 6,
            if (entry.$2 == 'COMPLETED') 'verifiedScore': 1000,
          },
      ],
    })!;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: Scaffold(
            body: WeeklyTournamentCalendar(
              overview: overview,
              selectedDate: '2026-11-28',
              accountScoped: true,
              compact: true,
              onSelect: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final calendar = tester.getRect(
      find.byKey(const Key('weekly-tournament-calendar')),
    );
    expect(calendar.height, lessThan(48));
    for (final date in [
      '2026-11-23',
      '2026-11-24',
      '2026-11-25',
      '2026-11-26',
      '2026-11-27',
      '2026-11-28',
      '2026-11-29',
    ]) {
      expect(find.byKey(Key('week-day-$date')), findsOneWidget);
    }
    final first = tester.getTopLeft(
      find.byKey(const Key('week-day-2026-11-23')),
    );
    final last = tester.getTopLeft(
      find.byKey(const Key('week-day-2026-11-29')),
    );
    expect(first.dy, last.dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small screens keep the four mode cards unclipped', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync(
      'pzd-wombo-home-small',
    );
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    await _pumpHome(tester, directory, size: const Size(320, 568));
    for (final key in [
      'tournament',
      'wombo-combo',
      'practice',
      'leaderboard',
    ]) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget);
      final rect = tester.getRect(finder);
      expect(rect.width, greaterThan(0));
      expect(rect.height, greaterThan(0));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('four home mode cards navigate to their flows', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd-wombo-nav');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    await _pumpHome(tester, directory);

    await tester.tap(find.byKey(const Key('wombo-combo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('wombo-start')), findsOneWidget);
    await tester.tap(find.byKey(const Key('wombo-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('wombo-play-title')), findsOneWidget);
    expect(find.byKey(const Key('wombo-budget')), findsOneWidget);
    expect(find.byKey(const ValueKey('celestial-queue-0')), findsOneWidget);
    expect(find.byKey(const Key('offer-tray-frame')), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('practice')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('practice-easy')), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.scrollUntilVisible(find.byKey(const Key('leaderboard')), 120);
    await tester.tap(find.byKey(const Key('leaderboard')));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('nav-back')), findsOneWidget);
    expect(find.byKey(const Key('home-title')), findsNothing);
  });
}
