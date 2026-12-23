import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const boards = [
    ('E1.json', 'E1', 5, 15),
    ('M1.json', 'M1', 6, 12),
    ('H1.json', 'H1', 7, 10),
  ];

  const viewports = [Size(320, 568), Size(390, 844), Size(430, 932)];

  for (final board in boards) {
    for (final viewport in viewports) {
      testWidgets(
        '${board.$2} ${board.$3}x${board.$3} layout fits ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          await _pumpRankedPlay(
            tester,
            fixture: board.$1,
            label: board.$2,
            viewport: viewport,
            locale: const Locale('tr'),
          );

          expect(find.text(board.$2), findsWidgets);
          expect(find.byKey(const Key('play-score')), findsOneWidget);
          expect(find.byKey(const Key('play-idle')), findsOneWidget);
          expect(find.textContaining('Hamle süresi'), findsOneWidget);
          _expectScorePinnedAboveMoves(tester);
          expect(
            tester
                .widget<Text>(find.byKey(const Key('play-moves-remaining')))
                .data,
            '${board.$4}',
          );
          expect(find.text('Hamle kaldı'), findsOneWidget);
          expect(find.textContaining('Bir parça seç'), findsNothing);
          expect(find.textContaining('${board.$4} kaldı'), findsNothing);
          expect(
            find.bySemanticsLabel(
              TournamentCopy(const Locale('tr')).objective(board.$4, board.$3),
            ),
            findsOneWidget,
          );

          final screen = tester.getSize(find.byType(MaterialApp));
          final boardRect = tester.getRect(find.byKey(const Key('play-board')));
          final trayRect = tester.getRect(
            find.byKey(const Key('offer-tray-frame')),
          );
          expect(boardRect.width, closeTo(boardRect.height, 0.5));
          expect(boardRect.left, greaterThanOrEqualTo(-0.5));
          expect(boardRect.top, greaterThanOrEqualTo(-0.5));
          expect(boardRect.right, lessThanOrEqualTo(screen.width + 0.5));
          expect(boardRect.bottom, lessThanOrEqualTo(screen.height + 0.5));
          expect(trayRect.left, greaterThanOrEqualTo(-0.5));
          expect(trayRect.right, lessThanOrEqualTo(screen.width + 0.5));
          expect(trayRect.bottom, lessThanOrEqualTo(screen.height + 0.5));
          expect(boardRect.bottom, lessThanOrEqualTo(trayRect.top + 0.5));

          final queue = find.byType(Column);
          expect(queue, findsWidgets);
          final queueFinder = find.bySemanticsLabel('Sıradaki satırlar');
          if (queueFinder.evaluate().isNotEmpty) {
            final queueRect = tester.getRect(queueFinder);
            expect(queueRect.left, greaterThanOrEqualTo(-0.5));
            expect(queueRect.right, lessThanOrEqualTo(screen.width + 0.5));
            expect(queueRect.bottom, lessThanOrEqualTo(boardRect.top + 1));
            expect(queueRect.width, lessThanOrEqualTo(boardRect.width + 1));
          }

          if (viewport.height >= 844 && viewport.width >= 390) {
            expect(boardRect.width / screen.width, greaterThanOrEqualTo(0.90));
            expect(boardRect.width / screen.width, lessThanOrEqualTo(0.96));
          }

          final cell = tester.getSize(
            find.byKey(const ValueKey('board-ink-0-0')),
          );
          expect(cell.width, closeTo(cell.height, 0.5));
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        },
      );
    }
  }

  testWidgets('large text keeps tournament HUD and board unclipped', (
    tester,
  ) async {
    await _pumpRankedPlay(
      tester,
      fixture: 'H1.json',
      label: 'H1',
      viewport: const Size(320, 568),
      locale: const Locale('tr'),
      textScaler: const TextScaler.linear(1.6),
    );

    expect(find.text('Hamle kaldı'), findsOneWidget);
    expect(find.textContaining('Bir parça seç'), findsNothing);
    _expectScorePinnedAboveMoves(tester);
    final screen = tester.getSize(find.byType(MaterialApp));
    final boardRect = tester.getRect(find.byKey(const Key('play-board')));
    final trayRect = tester.getRect(find.byKey(const Key('offer-tray-frame')));
    expect(boardRect.width, closeTo(boardRect.height, 0.5));
    expect(boardRect.right, lessThanOrEqualTo(screen.width + 0.5));
    expect(trayRect.bottom, lessThanOrEqualTo(screen.height + 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('large score stays trailing on a narrow screen', (tester) async {
    await _pumpRankedPlay(
      tester,
      fixture: 'H1.json',
      label: 'H1',
      viewport: const Size(320, 568),
      locale: const Locale('tr'),
      textScaler: const TextScaler.linear(1.6),
      score: 123456,
    );

    expect(
      tester.widget<Text>(find.byKey(const Key('play-score'))).data,
      '123456',
    );
    _expectScorePinnedAboveMoves(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice play keeps the existing budget line', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync('pzd68-practice');
    TutorialStore.forDirectory(directory).markCompleted();
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      TournamentUatApp(
        config: const UatConfig(
          baseUrl: 'http://127.0.0.1',
          bearer: 'Bearer test',
          playerLabel: 'pzd68-practice',
        ),
        api: _practiceApi(),
        stateDirectory: directory,
        haptics: const SilentTournamentHaptics(),
        locale: const Locale('en'),
      ),
    );
    await _pumpUntil(tester, find.byKey(const Key('practice')));
    await tester.ensureVisible(find.byKey(const Key('practice')));
    await tester.tap(find.byKey(const Key('practice')));
    await _pumpUntil(tester, find.byKey(const Key('practice-easy')));
    await tester.tap(find.byKey(const Key('practice-easy')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('practice-budget')), findsOneWidget);
    expect(find.textContaining('5×5 board, 15 moves'), findsOneWidget);
    expect(find.text('Hamle kaldı'), findsNothing);
  });
}

Future<void> _pumpRankedPlay(
  WidgetTester tester, {
  required String fixture,
  required String label,
  required Size viewport,
  required   Locale locale,
  TextScaler? textScaler,
  int score = 0,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final directory = Directory.systemTemp.createTempSync('pzd68-layout');
  TutorialStore.forDirectory(directory).markCompleted();
  addTearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  final document = jsonDecode(
    File('test/tournament/fixtures/v4/$fixture').readAsStringSync(),
  ) as Map<String, Object?>;
  final api = ScriptedUatApi((method, path, body) async {
    if (method == 'POST' && path.endsWith('/session')) {
      return const UatHttpResult(201, {'sessionSecret': 'secret'});
    }
    if (path.endsWith('/claims/daily')) {
      return const UatHttpResult(201, {
        'seriesId': '55555555-5555-4555-8555-555555555555',
        'status': 'ACTIVE',
        'original': true,
      });
    }
    if (path.endsWith('/board')) {
      return UatHttpResult(200, {
        'ordinal': document['ordinal'],
        'ordinalLabel': label,
        'seriesScore': score,
        'score': score,
        'awaitAdvance': false,
        'resultsPublished': false,
        'boardRevision': 0,
        'writerGeneration': 1,
        'idleDeadlineAtMs':
            DateTime.now().millisecondsSinceEpoch + 5 * 60 * 1000,
        'serverNowMs': DateTime.now().millisecondsSinceEpoch,
        'state': document['initialState'],
      });
    }
    return const UatHttpResult(404, {'error': 'NOT_FOUND'});
  });

  await tester.pumpWidget(
    TournamentUatApp(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'pzd68',
      ),
      api: api,
      stateDirectory: directory,
      haptics: const SilentTournamentHaptics(),
      locale: locale,
      textScaler: textScaler,
    ),
  );
  await _pumpUntil(tester, find.byKey(const Key('primary-action')));
  await tester.ensureVisible(find.byKey(const Key('primary-action')));
  await tester.tap(find.byKey(const Key('primary-action')));
  await _pumpUntil(tester, find.byKey(const Key('play-board')));
  tester.view.physicalSize = viewport;
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

ScriptedUatApi _practiceApi() {
  return ScriptedUatApi((method, path, body) async {
    if (method == 'POST' && path.endsWith('/session')) {
      return const UatHttpResult(201, {'sessionSecret': 'secret'});
    }
    if (path.endsWith('/claims/daily')) {
      return const UatHttpResult(201, {
        'seriesId': '55555555-5555-4555-8555-555555555555',
        'status': 'ACTIVE',
        'original': true,
      });
    }
    return const UatHttpResult(404, {'error': 'NOT_FOUND'});
  });
}

void _expectScorePinnedAboveMoves(WidgetTester tester) {
  final screen = tester.getSize(find.byType(MaterialApp));
  final score = tester.getRect(find.byKey(const Key('play-score')));
  final idle = tester.getRect(find.textContaining('Hamle süresi'));
  final moves = tester.getRect(find.byKey(const Key('play-moves-remaining')));
  final caption = tester.getRect(find.byKey(const Key('play-moves-caption')));
  expect(score.left, greaterThan(idle.right + 4));
  expect(score.right, closeTo(caption.right, 1.5));
  expect(score.right, closeTo(moves.right, 8));
  expect(score.bottom, lessThanOrEqualTo(moves.top + 0.5));
  expect(score.right, lessThanOrEqualTo(screen.width - 8));
  expect(score.left, greaterThanOrEqualTo(-0.5));
  expect(tester.takeException(), isNull);
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  await tester.pump();
  for (var i = 0; i < 80; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsOneWidget);
}
