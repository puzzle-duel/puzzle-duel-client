import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_top_banner.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_prediction_config.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

Map<String, Object?> _calendar({
  required bool accountScoped,
  required Map<String, Map<String, Object?>> dayOverrides,
  int? completedDayCount,
  String? currentTournamentDate,
}) {
  const dates = [
    '2026-11-23',
    '2026-11-24',
    '2026-11-25',
    '2026-11-26',
    '2026-11-27',
    '2026-11-28',
    '2026-11-29',
  ];
  return {
    'weekStartUtc': '2026-11-23',
    'weekEndUtc': '2026-11-29',
    'serverNowMs': 1,
    'currentTournamentDate': currentTournamentDate ?? '2026-11-28',
    'completedDayCount': completedDayCount ?? (accountScoped ? 4 : 0),
    'playablePastDayCount': accountScoped ? 2 : 0,
    'accountScoped': accountScoped,
    'days': [
      for (final date in dates)
        {
          'date': date,
          'status': date == '2026-11-29'
              ? 'LOCKED_FUTURE'
              : date == '2026-11-28'
              ? 'COMPLETED'
              : date == '2026-11-24'
              ? 'IN_PROGRESS'
              : date == '2026-11-25'
              ? 'COMPLETED'
              : 'AVAILABLE_PAST',
          'isToday': date == '2026-11-28',
          'canStart':
              accountScoped && (date == '2026-11-23' || date == '2026-11-26'),
          'canResume': accountScoped && date == '2026-11-24',
          'canViewResults':
              accountScoped && (date == '2026-11-28' || date == '2026-11-25'),
          'completedBoardCount': date == '2026-11-24'
              ? 3
              : (date == '2026-11-28' || date == '2026-11-25')
              ? 6
              : 0,
          'totalBoardCount': 6,
          if (date == '2026-11-28') ...{
            'seriesId': 'series-sat',
            'verifiedScore': 10600,
            'completionTiming': 'ON_TIME',
          },
          if (date == '2026-11-25') ...{
            'seriesId': 'series-wed',
            'verifiedScore': 8000,
            'completionTiming': 'LATE',
          },
          if (date == '2026-11-24') 'seriesId': 'series-tue',
          ...?dayOverrides[date],
        },
    ],
  };
}

Future<TournamentController> _pumpHome(
  WidgetTester tester, {
  required ScriptedUatApi api,
  Locale? locale,
}) async {
  final dir = Directory.systemTemp.createTempSync('pzd55-sel-iso');
  TutorialStore.forDirectory(dir).markCompleted();
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    TournamentUatApp(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'iso',
      ),
      api: api,
      stateDirectory: dir,
      locale: locale,
    ),
  );
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (find.byKey(const Key('home-daily-card')).evaluate().isNotEmpty) break;
  }
  expect(find.byKey(const Key('home-daily-card')), findsOneWidget);
  return tester
      .widget<AppTopBannerHost>(find.byKey(const Key('tournament-status-host')))
      .controller;
}

void _expectHomeProgress(
  WidgetTester tester, {
  required int completed,
  int? active,
}) {
  expect(completed, inInclusiveRange(0, 6));
  expect(
    find.descendant(
      of: find.byKey(const Key('home-daily-card')),
      matching: find.text('E1'),
    ),
    findsNothing,
  );
  for (var index = 1; index <= 6; index++) {
    final pip = find.byKey(ValueKey('home-pip-$index'));
    expect(pip, findsOneWidget);
    final label = tester.widget<Text>(
      find.descendant(of: pip, matching: find.text('$index')),
    );
    expect(label.style?.fontSize, 10);
    expect(
      label.style?.color,
      index <= completed
          ? const [
              GameTokens.scoreGlow,
              GameTokens.scoreGlow,
              GameTokens.scoreGlow,
              GameTokens.diamondFill,
              GameTokens.diamondFill,
              GameTokens.easyAccent,
            ][index - 1]
          : GameTokens.textMuted,
    );
    final box = tester.widget<Container>(
      find.descendant(of: pip, matching: find.byType(Container)),
    );
    final decoration = box.decoration! as BoxDecoration;
    expect(
      tester
          .getSize(find.descendant(of: pip, matching: find.byType(Container)))
          .height,
      8,
    );
    expect(
      decoration.color,
      index <= completed
          ? const [
              GameTokens.scoreGlow,
              GameTokens.scoreGlow,
              GameTokens.scoreGlow,
              GameTokens.diamondFill,
              GameTokens.diamondFill,
              GameTokens.easyAccent,
            ][index - 1]
          : GameTokens.surfaceHigh,
    );
    if (active == index) {
      final border = decoration.border! as Border;
      expect(border.top.color, GameTokens.textPrimary);
      expect(border.top.width, 1);
    } else {
      expect(decoration.border, isNull);
    }
  }
}

ScriptedUatApi _verifiedApi(Map<String, Object?> calendar) {
  return ScriptedUatApi((method, path, body) async {
    if (path.endsWith('/session') && method == 'POST') {
      return const UatHttpResult(201, {
        'playerId': '11111111-1111-4111-8111-111111111111',
        'sessionSecret': 'secret',
      });
    }
    if (path.endsWith('/calendar')) return UatHttpResult(200, calendar);
    return const UatHttpResult(404, {'error': 'NOT_FOUND'});
  });
}

Map<String, Object?> _sundayWeek() => _calendar(
  accountScoped: true,
  completedDayCount: 7,
  currentTournamentDate: '2026-11-29',
  dayOverrides: {
    '2026-11-28': {'isToday': false},
    '2026-11-29': {
      'status': 'COMPLETED',
      'isToday': true,
      'canStart': false,
      'canResume': false,
      'canViewResults': true,
      'completedBoardCount': 6,
      'totalBoardCount': 6,
      'seriesId': 'series-sun',
      'verifiedScore': 11600,
      'completionTiming': 'ON_TIME',
    },
  },
);

void _staleSundayGameplay(TournamentController live) {
  live.activeManifestUtcDate = '2026-11-29';
  live.seriesId = 'series-sun';
  live.day = const TournamentDay(
    seriesId: 'series-sun',
    original: true,
    claimStatus: 'ACTIVE',
    ordinal: 2,
    ordinalLabel: 'E2',
    seriesScore: 1500,
    turnsUsed: 4,
  );
  live.results = const {'all': 11600, 'onTimeAwarded': true};
  live.selectedTournamentDate = '2026-11-29';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Sat completed score does not leak onto unplayed Monday selection',
    (tester) async {
      final api = ScriptedUatApi((method, path, body) async {
        if (path.endsWith('/session') && method == 'POST') {
          return const UatHttpResult(201, {
            'playerId': '11111111-1111-4111-8111-111111111111',
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/calendar')) {
          return UatHttpResult(
            200,
            _calendar(accountScoped: true, dayOverrides: {}),
          );
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final live = await _pumpHome(tester, api: api);
      live.activeManifestUtcDate = '2026-11-28';
      live.seriesId = 'series-sat';
      live.day = const TournamentDay(
        seriesId: 'series-sat',
        original: true,
        claimStatus: 'COMPLETED',
        ordinal: 6,
        seriesScore: 10600,
        resultsPublished: true,
      );
      live.results = {'all': 10600, 'onTimeAwarded': true};
      live.selectedTournamentDate = '2026-11-28';
      live.notifyListeners();
      await tester.pump();
      expect(find.textContaining('10,600'), findsWidgets);
      expect(find.text('View results'), findsOneWidget);
      _expectHomeProgress(tester, completed: 6);

      live.selectTournamentDay('2026-11-23');
      await tester.pump();
      expect(find.textContaining('10,600'), findsNothing);
      expect(find.textContaining('On-Time'), findsNothing);
      expect(find.text('—'), findsWidgets);
      _expectHomeProgress(tester, completed: 0);
    },
  );

  testWidgets('active Tuesday progress does not leak onto Monday', (
    tester,
  ) async {
    final api = ScriptedUatApi((method, path, body) async {
      if (path.endsWith('/session') && method == 'POST') {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/calendar')) {
        return UatHttpResult(
          200,
          _calendar(accountScoped: true, dayOverrides: {}),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final live = await _pumpHome(tester, api: api);
    live.activeManifestUtcDate = '2026-11-24';
    live.seriesId = 'series-tue';
    live.day = const TournamentDay(
      seriesId: 'series-tue',
      original: true,
      claimStatus: 'ACTIVE',
      ordinal: 4,
      ordinalLabel: 'M1',
      seriesScore: 2100,
    );
    live.selectedTournamentDate = '2026-11-24';
    live.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 3, active: 4);

    live.selectTournamentDay('2026-11-23');
    await tester.pump();
    expect(find.textContaining('2,100'), findsNothing);
    expect(find.text('—'), findsWidgets);
    expect(find.text('Start challenge'), findsOneWidget);
    _expectHomeProgress(tester, completed: 0);
  });

  testWidgets('completed Wednesday shows only Wednesday score/timing', (
    tester,
  ) async {
    final api = ScriptedUatApi((method, path, body) async {
      if (path.endsWith('/session') && method == 'POST') {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/calendar')) {
        return UatHttpResult(
          200,
          _calendar(accountScoped: true, dayOverrides: {}),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final live = await _pumpHome(tester, api: api);
    live.activeManifestUtcDate = '2026-11-28';
    live.seriesId = 'series-sat';
    live.day = const TournamentDay(
      seriesId: 'series-sat',
      original: true,
      claimStatus: 'COMPLETED',
      seriesScore: 10600,
      resultsPublished: true,
    );
    live.results = {'all': 10600, 'onTimeAwarded': true};
    live.selectTournamentDay('2026-11-25');
    await tester.pump();
    expect(find.textContaining('8,000'), findsWidgets);
    expect(find.text('On-Time'), findsNothing);
    expect(find.textContaining('On-Time badge'), findsNothing);
    expect(find.textContaining('10,600'), findsNothing);
    expect(find.text('View results'), findsOneWidget);
    _expectHomeProgress(tester, completed: 6);
  });

  testWidgets('future Sunday cannot start and shows no foreign score', (
    tester,
  ) async {
    final api = ScriptedUatApi((method, path, body) async {
      if (path.endsWith('/session') && method == 'POST') {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/calendar')) {
        return UatHttpResult(
          200,
          _calendar(accountScoped: true, dayOverrides: {}),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final live = await _pumpHome(tester, api: api);
    live.activeManifestUtcDate = '2026-11-28';
    live.day = const TournamentDay(
      seriesId: 'series-sat',
      original: true,
      claimStatus: 'COMPLETED',
      seriesScore: 10600,
      resultsPublished: true,
    );
    live.results = {'all': 10600, 'onTimeAwarded': true};
    live.selectTournamentDay('2026-11-29');
    await tester.pump();
    expect(find.textContaining('10,600'), findsNothing);
    final button = tester.widget<FilledButton>(
      find.descendant(
        of: find.byKey(const Key('primary-action')),
        matching: find.byType(FilledButton),
      ),
    );
    expect(button.onPressed, isNull);
    _expectHomeProgress(tester, completed: 0);
  });

  testWidgets('guest mode hides personal score and board pips', (tester) async {
    final api = ScriptedUatApi((method, path, body) async {
      if (path.endsWith('/session') && method == 'POST') {
        return const UatHttpResult(201, {
          'playerId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/calendar')) {
        return UatHttpResult(
          200,
          _calendar(accountScoped: false, dayOverrides: {}),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final live = await _pumpHome(tester, api: api);
    live.applyGuestSessionAfterLogout(rankedAuthRequired: true);
    live.weeklyOverview = WeeklyTournamentOverview.tryParse(
      _calendar(accountScoped: false, dayOverrides: {}),
    );
    live.selectedTournamentDate = '2026-11-28';
    live.notifyListeners();
    await tester.pump();
    expect(find.textContaining('10,600'), findsNothing);
    expect(find.text('Join tournament'), findsWidgets);
    expect(find.byKey(const ValueKey('home-pip-1')), findsNothing);
    expect(find.byType(FilledButton), findsWidgets);
  });

  testWidgets(
    'completed Sunday overrides stale active gameplay with six difficulty-colored pips',
    (tester) async {
      final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
      _staleSundayGameplay(live);
      live.notifyListeners();
      await tester.pump();
      expect(find.textContaining('Weekly progress · 7/7'), findsOneWidget);
      expect(find.text("Today's tournament completed"), findsOneWidget);
      expect(find.text('Verified score'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Verified score')).style?.color,
        GameTokens.scoreGlow,
      );
      expect(find.textContaining('11,600'), findsWidgets);
      expect(find.textContaining('1,500'), findsNothing);
      expect(find.text('On-Time'), findsNothing);
      expect(find.text('View results'), findsOneWidget);
      _expectHomeProgress(tester, completed: 6);
    },
  );

  testWidgets(
    'completed manifest without active gameplay is six difficulty-colored pips',
    (tester) async {
      final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
      live.day = null;
      live.seriesId = null;
      live.activeManifestUtcDate = null;
      live.results = const {};
      live.selectedTournamentDate = '2026-11-29';
      live.notifyListeners();
      await tester.pump();
      expect(find.textContaining('11,600'), findsWidgets);
      expect(find.text('View results'), findsOneWidget);
      _expectHomeProgress(tester, completed: 6);
    },
  );

  testWidgets(
    'switching completed, unplayed, and in-progress manifests stays isolated',
    (tester) async {
      final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
      _staleSundayGameplay(live);
      live.notifyListeners();
      await tester.pump();
      _expectHomeProgress(tester, completed: 6);
      expect(find.textContaining('11,600'), findsWidgets);

      live.selectTournamentDay('2026-11-23');
      await tester.pump();
      _expectHomeProgress(tester, completed: 0);
      expect(find.textContaining('11,600'), findsNothing);
      expect(find.text('Start challenge'), findsOneWidget);

      live.activeManifestUtcDate = '2026-11-24';
      live.seriesId = 'series-tue';
      live.day = const TournamentDay(
        seriesId: 'series-tue',
        original: true,
        claimStatus: 'ACTIVE',
        ordinal: 4,
        ordinalLabel: 'M1',
        seriesScore: 2100,
        turnsUsed: 2,
      );
      live.selectTournamentDay('2026-11-24');
      live.notifyListeners();
      await tester.pump();
      _expectHomeProgress(tester, completed: 3, active: 4);
      expect(find.textContaining('2,100'), findsWidgets);
      expect(find.textContaining('11,600'), findsNothing);
      expect(find.text('Continue tournament'), findsOneWidget);

      live.day = const TournamentDay(
        seriesId: 'series-tue',
        original: true,
        claimStatus: 'ACTIVE',
        ordinal: 2,
        ordinalLabel: 'E2',
        seriesScore: 400,
        turnsUsed: 2,
      );
      live.notifyListeners();
      await tester.pump();
      _expectHomeProgress(tester, completed: 3);

      live.selectTournamentDay('2026-11-29');
      await tester.pump();
      _expectHomeProgress(tester, completed: 6);
      expect(find.textContaining('11,600'), findsWidgets);
      expect(find.textContaining('2,100'), findsNothing);
      expect(find.text('View results'), findsOneWidget);
    },
  );

  testWidgets('same-date series or account mismatch cannot leak gameplay', (
    tester,
  ) async {
    final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
    live.activeManifestUtcDate = '2026-11-29';
    live.seriesId = 'series-other';
    live.day = const TournamentDay(
      seriesId: 'series-sun',
      original: true,
      claimStatus: 'ACTIVE',
      ordinal: 2,
      seriesScore: 1500,
      turnsUsed: 4,
    );
    live.selectedTournamentDate = '2026-11-29';
    live.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 6);
    expect(find.textContaining('1,500'), findsNothing);
    expect(find.textContaining('11,600'), findsWidgets);

    live.seriesId = 'series-other';
    live.activeManifestUtcDate = '2026-11-24';
    live.day = const TournamentDay(
      seriesId: 'series-tue',
      original: true,
      claimStatus: 'ACTIVE',
      ordinal: 2,
      seriesScore: 1500,
      turnsUsed: 4,
    );
    live.selectTournamentDay('2026-11-24');
    live.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 3);
    expect(find.textContaining('1,500'), findsNothing);
  });

  testWidgets('unscoped account calendar ignores same-date active gameplay', (
    tester,
  ) async {
    final calendar = _calendar(
      accountScoped: false,
      dayOverrides: {
        '2026-11-24': {'completedBoardCount': 0, 'seriesId': 'series-tue'},
      },
    );
    final live = await _pumpHome(tester, api: _verifiedApi(calendar));
    live.activeManifestUtcDate = '2026-11-24';
    live.seriesId = 'series-tue';
    live.day = const TournamentDay(
      seriesId: 'series-tue',
      original: true,
      claimStatus: 'ACTIVE',
      ordinal: 4,
      seriesScore: 2100,
      turnsUsed: 2,
    );
    live.selectedTournamentDate = '2026-11-24';
    live.results = const {'all': 2100};
    live.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 0);
    expect(find.textContaining('2,100'), findsNothing);
  });

  testWidgets('recovery hides personal score and completed pips', (
    tester,
  ) async {
    final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
    _staleSundayGameplay(live);
    live.sessionRecoveryRequired = true;
    live.notifyListeners();
    await tester.pump();
    expect(find.text('Restore session'), findsOneWidget);
    expect(find.textContaining('11,600'), findsNothing);
    expect(find.textContaining('1,500'), findsNothing);
    _expectHomeProgress(tester, completed: 0);
  });

  testWidgets('Home pip labels are 1-6 in English and Turkish', (tester) async {
    final live = await _pumpHome(
      tester,
      api: _verifiedApi(_sundayWeek()),
      locale: const Locale('en'),
    );
    _staleSundayGameplay(live);
    live.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 6);
    expect(find.text('Verified score'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Verified score')).style?.color,
      GameTokens.scoreGlow,
    );
    expect(find.textContaining('11,600'), findsWidgets);

    final turkish = await _pumpHome(
      tester,
      api: _verifiedApi(_sundayWeek()),
      locale: const Locale('tr'),
    );
    _staleSundayGameplay(turkish);
    turkish.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 6);
    expect(find.text('Doğrulanmış puan'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Doğrulanmış puan')).style?.color,
      GameTokens.scoreGlow,
    );
    expect(find.textContaining('11.600'), findsWidgets);
    expect(find.text('E1'), findsNothing);
    expect(find.text('Zamanında'), findsNothing);
  });

  testWidgets('results pips keep protocol labels and difficulty colors', (
    tester,
  ) async {
    final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
    _staleSundayGameplay(live);
    live.notifyListeners();
    await tester.pump();
    _expectHomeProgress(tester, completed: 6);

    live.route = const TournamentRoute(place: TournamentPlace.results);
    live.notifyListeners();
    await tester.pump();
    expect(find.byKey(const ValueKey('home-pip-1')), findsNothing);
    const labels = ['E1', 'E2', 'E3', 'M1', 'M2', 'H1'];
    const colors = [
      GameTokens.easyAccent,
      GameTokens.easyAccent,
      GameTokens.easyAccent,
      GameTokens.mediumAccent,
      GameTokens.mediumAccent,
      GameTokens.hardAccent,
    ];
    for (var index = 0; index < labels.length; index++) {
      final pip = find.byKey(ValueKey('board-pip-${index + 1}'));
      expect(pip, findsOneWidget);
      expect(
        find.descendant(of: pip, matching: find.text(labels[index])),
        findsOneWidget,
      );
      final box = tester.widget<Container>(
        find.descendant(of: pip, matching: find.byType(Container)),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, colors[index]);
      expect(decoration.border, isNull);
    }
  });

  testWidgets('prediction opt-in does not change confirmed Home completion', (
    tester,
  ) async {
    addTearDown(() => TournamentPredictionConfig.debugOverride = null);
    for (final enabled in [false, true]) {
      TournamentPredictionConfig.debugOverride = enabled;
      final live = await _pumpHome(tester, api: _verifiedApi(_sundayWeek()));
      _staleSundayGameplay(live);
      live.notifyListeners();
      await tester.pump();
      expect(live.predictionPipelineEnabled, enabled);
      _expectHomeProgress(tester, completed: 6);
      expect(find.text('View results'), findsOneWidget);
      expect(find.textContaining('11,600'), findsWidgets);

      live.day = const TournamentDay(
        seriesId: 'series-tue',
        original: true,
        claimStatus: 'COMPLETED',
        ordinal: 6,
        resultsPublished: true,
        seriesScore: 9000,
      );
      live.activeManifestUtcDate = '2026-11-24';
      live.seriesId = 'series-tue';
      live.results = const {'all': 9000, 'onTimeAwarded': true};
      live.selectTournamentDay('2026-11-24');
      live.notifyListeners();
      await tester.pump();
      _expectHomeProgress(tester, completed: 3);
      expect(find.text('Verified score'), findsNothing);
      expect(find.textContaining('9,000'), findsNothing);
      expect(find.textContaining('11,600'), findsNothing);
    }
  });
}
