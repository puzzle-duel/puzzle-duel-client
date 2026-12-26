import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_page_route.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('offline status uses friendly copy then auto-dismisses', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-offline');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = ScriptedUatApi(
      (_, _, _) async => const UatHttpResult(0, {'error': 'OFFLINE'}),
    );
    await _pumpHome(tester, api, directory);
    await _waitFor(tester, find.byKey(const Key('tournament-status')));
    expect(find.text('No internet connection.'), findsOneWidget);
    expect(find.byKey(const Key('tournament-retry')), findsNothing);
    expect(find.byKey(const Key('daily-offline-icon')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No internet connection.'), findsNothing);
    expect(find.byKey(const Key('daily-offline-icon')), findsOneWidget);
  });

  testWidgets('success status fades away under normal motion', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-success');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    var online = false;
    final api = ScriptedUatApi((method, path, body) async {
      if (!online) return const UatHttpResult(0, {'error': 'OFFLINE'});
      if (path.endsWith('/session') && method == 'POST') {
        return const UatHttpResult(201, {
          'playerId': '33333333-3333-4333-8333-333333333333',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': 'series-ux',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return const UatHttpResult(200, {
          'ordinal': 1,
          'ordinalLabel': 'E1',
          'seriesScore': 0,
          'awaitAdvance': false,
          'resultsPublished': false,
          'state': {'turnsUsed': 0, 'moveLimit': 15, 'boardSize': 5},
        });
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    await _pumpHome(tester, api, directory);
    await _waitFor(tester, find.byKey(const Key('daily-offline-icon')));
    online = true;
    final refresh = tester.widget<RefreshIndicator>(
      find.byKey(const Key('home-refresh')),
    );
    await refresh.onRefresh();
    await tester.pump();
    await _waitFor(tester, find.text('Tournament info updated.'));
    expect(find.text('Tournament info updated.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2800));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tournament info updated.'), findsNothing);
  });

  testWidgets('reduced motion auto-dismisses offline banner after hold', (
    tester,
  ) async {
    TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: true,
      reduceMotion: true,
    );
    addTearDown(() {
      TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
          .clearAccessibilityFeaturesTestValue();
    });
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-motion');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = ScriptedUatApi(
      (_, _, _) async => const UatHttpResult(0, {'error': 'OFFLINE'}),
    );
    await _pumpHome(tester, api, directory);
    await _waitFor(tester, find.byKey(const Key('tournament-status')));
    await tester.pump(const Duration(milliseconds: 4500));
    await tester.pump();
    expect(find.byKey(const Key('tournament-status')), findsNothing);
    expect(find.byKey(const Key('daily-offline-icon')), findsOneWidget);
  });

  testWidgets('home leaderboard uses pushed route and pops to home', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-lb');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = _onlineApi();
    await _pumpHome(tester, api, directory);
    await tester.drag(
      find.byKey(const Key('home-scroll')),
      const Offset(0, -480),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leaderboard')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('league-title')), findsOneWidget);
    expect(find.byKey(const Key('home-title')), findsNothing);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(navigator.canPop(), isTrue);
    await tester.tap(find.byKey(const Key('league-back')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('home-daily-card')), findsOneWidget);
    expect(find.byKey(const Key('league-title')), findsNothing);
  });

  testWidgets('system back pops pushed leaderboard to home', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-sysback');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = _onlineApi();
    await _pumpHome(tester, api, directory);
    await tester.drag(
      find.byKey(const Key('home-scroll')),
      const Offset(0, -480),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leaderboard')));
    await _pumpFrames(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(await navigator.maybePop(), isTrue);
    await _pumpFrames(tester);
    expect(find.byKey(const Key('home-daily-card')), findsOneWidget);
  });

  testWidgets('practice picker shows title beside back arrow', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-practice');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = _onlineApi();
    await _pumpHome(tester, api, directory);
    await tester.drag(
      find.byKey(const Key('home-scroll')),
      const Offset(0, -480),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('practice')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('practice-title')), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    final back = tester.getCenter(find.byKey(const Key('nav-back')));
    final title = tester.getCenter(find.byKey(const Key('practice-title')));
    expect((back.dy - title.dy).abs(), lessThan(8));
    expect(title.dx, greaterThan(back.dx));
  });

  testWidgets('active practice leave still asks before popping', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-leave');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = _onlineApi();
    await _pumpHome(tester, api, directory);
    await tester.drag(
      find.byKey(const Key('home-scroll')),
      const Offset(0, -480),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('practice')));
    await _pumpFrames(tester);
    await tester.tap(find.byKey(const Key('practice-easy')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final session = tester
        .widget<CelestialPlayBoard>(find.byType(CelestialPlayBoard))
        .session;
    final state = session.view.canonicalState!;
    expect(state.boardSize, 7);
    expect(state.moveLimit, 21);
    final move = _legal(state);
    await tester.tap(find.byKey(ValueKey('offer-slot-${move.offer}')));
    await tester.pump();
    await tester.tap(
      find.byKey(ValueKey('board-ink-${move.tap.row}-${move.tap.column}')),
    );
    await tester.pump();
    expect(session.view.canonicalState!.turnsUsed, state.turnsUsed + 1);
    for (var frame = 0; frame < 80 && session.view.isResolving; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(session.view.acceptsInput, isTrue);

    await tester.tap(find.byKey(const Key('nav-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Leave this game?'), findsOneWidget);
    await tester.tap(find.text('Keep playing'));
    await tester.pump();
    expect(find.byKey(const Key('practice-title')), findsOneWidget);
  });

  testWidgets('TR locale and large text scale keep practice header row', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-locale');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = _onlineApi();
    await _pumpHome(
      tester,
      api,
      directory,
      locale: const Locale('tr'),
      textScaler: const TextScaler.linear(1.3),
    );
    await tester.drag(
      find.byKey(const Key('home-scroll')),
      const Offset(0, -480),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('practice')));
    await _pumpFrames(tester);
    expect(find.text('Pratik Yap'), findsOneWidget);
    final back = tester.getCenter(find.byKey(const Key('nav-back')));
    final title = tester.getCenter(find.byKey(const Key('practice-title')));
    expect((back.dy - title.dy).abs(), lessThan(16));
  });

  testWidgets('friendly status copy has no technical jargon', (tester) async {
    const en = TournamentCopy(Locale('en'));
    const tr = TournamentCopy(Locale('tr'));
    for (final copy in [en, tr]) {
      final blobs = [
        copy.tournamentSyncing,
        copy.tournamentRefreshSuccess,
        copy.cachedTournamentBody,
        copy.connectionUnavailable,
        copy.offline,
        copy.timedOut,
        copy.unauthorized,
      ].join(' ').toLowerCase();
      expect(blobs.contains('sunucu'), isFalse);
      expect(blobs.contains('snapshot'), isFalse);
      expect(blobs.contains('cache'), isFalse);
      expect(blobs.contains('backend'), isFalse);
      expect(blobs.contains('önbellek'), isFalse);
    }
    expect(tr.tournamentSyncing, 'Turnuva bilgileri güncelleniyor…');
    expect(tr.tournamentRefreshSuccess, 'Turnuva bilgileri güncellendi.');
    expect(tr.cachedTournamentBody, 'Son turnuva bilgilerin gösteriliyor.');
    expect(tr.connectionUnavailable, 'İnternet bağlantısı yok.');
    expect(tr.timedOut, 'Bağlantı zaman aşımına uğradı.');
    expect(tr.noConnection, 'Bağlantı yok');
  });

  testWidgets('opaque backdrop + page route composition (UX-03)', (
    tester,
  ) async {
    // Dark celestial shell uses opaque GameTokens.bgDeep.
    await tester.pumpWidget(
      _backdropHarness(
        brightness: Brightness.dark,
        child: const ArcadeBackdrop(child: Text('home-dark')),
      ),
    );
    await tester.pump();
    expect(find.text('home-dark'), findsOneWidget);
    expect(find.byType(ArcadeBackdrop), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(ArcadeBackdrop))).brightness,
      Brightness.dark,
    );
    expect(
      _opaqueBackdropBases(tester, expected: GameTokens.bgDeep),
      greaterThanOrEqualTo(1),
    );

    // Light celestial shell uses a different opaque base (not bgDeep).
    await tester.pumpWidget(
      _backdropHarness(
        brightness: Brightness.light,
        child: const ArcadeBackdrop(child: Text('home-light')),
      ),
    );
    await tester.pump();
    expect(find.text('home-light'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.byType(ArcadeBackdrop))).brightness,
      Brightness.light,
    );
    expect(
      _opaqueBackdropBases(tester, expected: _celestialLightOpaqueBase),
      greaterThanOrEqualTo(1),
    );
    expect(
      _opaqueBackdropBases(tester, expected: GameTokens.bgDeep),
      0,
      reason: 'light celestial must not fall back to dark bgDeep',
    );

    // Gameplay isolation: plain shell stays bgDeep even under light theme.
    await tester.pumpWidget(
      _backdropHarness(
        brightness: Brightness.light,
        child: const ArcadeBackdrop(
          celestial: false,
          child: Text('board-plain'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('board-plain'), findsOneWidget);
    expect(find.byKey(const Key('app-celestial-clouds')), findsNothing);
    expect(
      _opaqueBackdropBases(tester, expected: GameTokens.bgDeep),
      greaterThanOrEqualTo(1),
    );

    // Opaque tournament page-route composition under dark celestial shells.
    late final BuildContext navContext;
    await tester.pumpWidget(
      _backdropHarness(
        brightness: Brightness.dark,
        child: Builder(
          builder: (context) {
            navContext = context;
            return const ArcadeBackdrop(child: Text('home-surface'));
          },
        ),
      ),
    );
    await tester.pump();
    final route = tournamentPageRoute<void>(
      builder: (_) => _backdropHarness(
        brightness: Brightness.dark,
        child: const ArcadeBackdrop(child: Text('leaf-surface')),
      ),
    );
    expect(route.opaque, isTrue);
    expect(route.barrierColor, isNull);
    unawaited(Navigator.of(navContext).push(route));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('leaf-surface'), findsOneWidget);
    expect(
      _opaqueBackdropBases(tester, expected: GameTokens.bgDeep),
      greaterThanOrEqualTo(2),
      reason: 'home + leaf celestial shells must each paint an opaque base',
    );
    for (final scaffold in tester.widgetList<Scaffold>(
      find.byType(Scaffold, skipOffstage: false),
    )) {
      // Transparent scaffolds are fail-closed by ArcadeBackdrop opacity above.
      expect(scaffold.backgroundColor, Colors.transparent);
    }
  });

  testWidgets('home stays stable after repeated push/pop navigation', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd43-ux-navstab');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final api = _onlineApi();
    await _pumpHome(tester, api, directory);
    for (var i = 0; i < 3; i++) {
      await tester.drag(
        find.byKey(const Key('home-scroll')),
        const Offset(0, -480),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leaderboard')));
      await _pumpFrames(tester);
      await tester.tap(find.byKey(const Key('league-back')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('home-daily-card')), findsOneWidget);
      await tester.drag(
        find.byKey(const Key('home-scroll')),
        const Offset(0, -480),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('practice')));
      await _pumpFrames(tester);
      await tester.tap(find.byKey(const Key('nav-back')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('home-daily-card')), findsOneWidget);
    }
  });
}

/// Opaque light-theme celestial base from [ArcadeBackdrop] (production contract).
const Color _celestialLightOpaqueBase = Color(0xFFE8ECF6);

/// Forces light/dark onto the backdrop tree (MaterialApp themeMode alone is
/// not reliable under this test binding for material_ui Theme selection).
Widget _backdropHarness({
  required Brightness brightness,
  required Widget child,
}) {
  final theme = (brightness == Brightness.dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true))
      .copyWith(scaffoldBackgroundColor: Colors.transparent);
  return MaterialApp(
    home: Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: child,
      ),
    ),
  );
}

/// Counts fully opaque [ColoredBox] layers under [ArcadeBackdrop] shells.
int _opaqueBackdropBases(WidgetTester tester, {required Color expected}) {
  expect(expected.a, 1.0, reason: 'backdrop base must be fully opaque');
  return tester
      .widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(ArcadeBackdrop),
          matching: find.byType(ColoredBox, skipOffstage: false),
        ),
      )
      .where((box) => box.color.a == 1.0 && box.color == expected)
      .length;
}

ScriptedUatApi _onlineApi() {
  return ScriptedUatApi((method, path, body) async {
    if (path.endsWith('/session') && method == 'POST') {
      return const UatHttpResult(201, {
        'playerId': '44444444-4444-4444-8444-444444444444',
        'sessionSecret': 'secret',
      });
    }
    if (path.endsWith('/claims/daily')) {
      return const UatHttpResult(201, {
        'seriesId': 'series-online',
        'status': 'ACTIVE',
        'original': true,
      });
    }
    if (path.endsWith('/board')) {
      return const UatHttpResult(200, {
        'ordinal': 1,
        'ordinalLabel': 'E1',
        'seriesScore': 0,
        'awaitAdvance': false,
        'resultsPublished': false,
        'state': {'turnsUsed': 0, 'moveLimit': 15, 'boardSize': 5},
      });
    }
    if (path.endsWith('/weeks')) {
      return const UatHttpResult(200, {
        'weeks': ['2026-11-17'],
      });
    }
    if (path.contains('/leaderboards/')) {
      return const UatHttpResult(200, {
        'state': 'PROVISIONAL',
        'rows': [
          {'rank': 1, 'score': 10, 'displayName': 'A'},
        ],
        'self': {'rank': 2, 'score': 5},
        'period': '2026-11-19',
      });
    }
    return const UatHttpResult(404, {'error': 'NOT_FOUND'});
  });
}

Future<void> _pumpFrames(WidgetTester tester, [int frames = 20]) async {
  await tester.pump();
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 80; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsOneWidget);
}

Future<void> _pumpHome(
  WidgetTester tester,
  ScriptedUatApi api,
  Directory directory, {
  Locale? locale,
  TextScaler? textScaler,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    TournamentUatApp(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'ux',
      ),
      api: api,
      stateDirectory: directory,
      haptics: const SilentTournamentHaptics(),
      locale: locale,
      textScaler: textScaler,
    ),
  );
  await tester.pump();
  for (var i = 0; i < 40; i++) {
    if (find.byKey(const Key('practice')).evaluate().isNotEmpty) break;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(find.byKey(const Key('practice')), findsOneWidget);
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final class _Move {
  const _Move(this.offer, this.tap);
  final int offer;
  final Coordinate tap;
}

_Move _legal(GameState state) {
  for (var offer = 0; offer < state.offers.length; offer++) {
    final piece = state.offers[offer].pieceOrNull;
    if (piece == null) continue;
    for (var row = 0; row < state.boardSize; row++) {
      for (var column = 0; column < state.boardSize; column++) {
        final tap = Coordinate(row: row, column: column);
        if (!canPlaceAt(
          boardSize: state.boardSize,
          cells: state.cells,
          blocked: state.blocked,
          piece: piece,
          tap: tap,
        )) {
          continue;
        }
        final applied = applyMove(state, Move(offerIndex: offer, tap: tap));
        if (applied is MoveApplied) {
          return _Move(offer, tap);
        }
      }
    }
  }
  throw StateError('no legal practice move');
}
