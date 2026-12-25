import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/ghost_movement_preview.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_fixtures.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

class _SilentApi extends UatApi {
  _SilentApi() : super(baseUrl: 'http://127.0.0.1:9', bearer: 'Bearer test');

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
    return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
  }
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Rect _spawnQueueRect(WidgetTester tester) {
  final finder = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('celestial-queue-');
  });
  expect(finder, findsWidgets);
  var rect = tester.getRect(finder.first);
  for (final element in finder.evaluate().skip(1)) {
    final box = element.renderObject! as RenderBox;
    final next = box.localToGlobal(Offset.zero) & box.size;
    rect = rect.expandToInclude(next);
  }
  return rect;
}

void _expectContinueLayout(WidgetTester tester) {
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final prompt = tester.getRect(find.byKey(const Key('tutorial-prompt')));
  final button = tester.getRect(find.byKey(const Key('tutorial-continue')));
  final spawn = _spawnQueueRect(tester);
  final board = tester.getRect(find.byKey(const Key('play-board')));
  final tray = tester.getRect(find.byKey(const Key('offer-tray-frame')));
  final scale = (screen.width / 390).clamp(0.78, 1.0);
  final expected = Size(195 * scale, 100 * scale);

  expect(button.top, greaterThanOrEqualTo(prompt.bottom - 0.5));
  expect(button.top - prompt.bottom, lessThanOrEqualTo(16));
  expect(button.bottom, lessThanOrEqualTo(spawn.top + 0.5));
  expect(button.bottom, lessThanOrEqualTo(board.top));
  expect(button.bottom, lessThan(tray.top));
  expect(button.overlaps(spawn), isFalse);
  expect(button.overlaps(board), isFalse);
  expect(button.overlaps(tray), isFalse);
  expect((button.center.dx - screen.width / 2).abs(), lessThan(1.5));
  expect(button.width, closeTo(expected.width, 1.5));
  expect(button.height, closeTo(expected.height, 1.5));
  expect(button.height, greaterThanOrEqualTo(48));
  expect(tray.height, 152);
  expect(find.byKey(const Key('tutorial-ready-title')), findsNothing);

  final buttonWidget = tester.widget<FilledButton>(
    find.byKey(const Key('tutorial-continue')),
  );
  final style = buttonWidget.style!;
  expect(
    style.backgroundColor!.resolve(const <WidgetState>{}),
    const Color(0xFF5CE1E6),
  );
  expect(
    style.foregroundColor!.resolve(const <WidgetState>{}),
    const Color(0xFF070B14),
  );
}

String _promptText(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(const Key('tutorial-prompt')),
          matching: find.byType(Text),
        ),
      )
      .toList();
  expect(texts, isNotEmpty);
  return texts.last.data!;
}

TournamentUatApp _app(Directory directory, {Locale? locale}) {
  return TournamentUatApp(
    config: const UatConfig(
      baseUrl: 'http://127.0.0.1:9',
      bearer: 'Bearer test',
      playerLabel: 'Guest',
    ),
    api: _SilentApi(),
    stateDirectory: directory,
    locale: locale,
    haptics: const SilentTournamentHaptics(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TutorialLaunchPolicy.debugAutoPresentOverride = null;
  });

  test('fresh install is eligible before bootstrap writes', () async {
    final fresh = Directory.systemTemp.createTempSync('pzd74-fresh');
    addTearDown(() {
      if (fresh.existsSync()) fresh.deleteSync(recursive: true);
    });
    expect(TutorialLaunchPolicy.shouldAutoPresent(fresh), isTrue);
    expect(TutorialLaunchPolicy.prepareAndShouldPresent(fresh), isTrue);
    expect(TutorialStore.forDirectory(fresh).load().started, isTrue);
    expect(TutorialStore.forDirectory(fresh).load().seen, isFalse);

    await PracticeIdentityStore(fresh).load();
    expect(File('${fresh.path}/practice-identity.json').existsSync(), isTrue);
    expect(TutorialLaunchPolicy.shouldAutoPresent(fresh), isTrue);
  });

  test('existing install evidence does not force tutorial', () {
    final existing = Directory.systemTemp.createTempSync('pzd74-existing');
    addTearDown(() {
      if (existing.existsSync()) existing.deleteSync(recursive: true);
    });
    File('${existing.path}/practice-identity.json').writeAsStringSync('{}');
    expect(TutorialLaunchPolicy.prepareAndShouldPresent(existing), isFalse);
    expect(TutorialStore.forDirectory(existing).load().completed, isTrue);
  });

  test('tutorial fixture chain stays engine-true and continuous', () {
    var celestial = startPinnedCelestialPractice(
      board: kTutorialFixture.state,
      supply: PracticeDynamicFunSupply(
        sessionSeed: kTutorialFixture.queueSeed,
        cycleIndex: 0,
        remainingPool: buildDynamicFunPermutationPool(
          sessionSeed: kTutorialFixture.queueSeed,
          cycleIndex: 0,
        ),
        recentShapes: const [],
        generatedCount: 0,
      ),
      queueSeed: kTutorialFixture.queueSeed,
    );
    var previousScore = 0;
    var previousTurns = 0;
    var previousQueue = celestial.nextRowIndex;
    for (final move in kTutorialFixture.moves) {
      final outcome = applyCelestialPracticeMove(
        celestial,
        Move(offerIndex: move.offerIndex, tap: move.tap),
      );
      expect(outcome.result, isA<MoveApplied>());
      final applied = outcome.result as MoveApplied;
      expect(applied.waves.length, move.expectedWaves);
      expect(applied.comboCount, move.expectedCombo);
      expect(applied.cumulativeComboByWave, move.expectedCumulative);
      expect(applied.finalState.score, move.expectedScore);
      expect(applied.finalState.score, greaterThan(previousScore));
      expect(applied.finalState.turnsUsed, previousTurns + 1);
      expect(outcome.state.nextRowIndex, greaterThan(previousQueue));
      previousScore = applied.finalState.score;
      previousTurns = applied.finalState.turnsUsed;
      previousQueue = outcome.state.nextRowIndex;
      celestial = outcome.state;
    }
    expect(comboCopyTr(2), 'BRAVO!');
    expect(comboCopyTr(5), 'İNANILMAZ!');
  });

  testWidgets('fresh bootstrap presents tutorial without debug override', (
    tester,
  ) async {
    TutorialLaunchPolicy.debugAutoPresentOverride = null;
    final directory = Directory.systemTemp.createTempSync('pzd74-boot');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(directory));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('tutorial-prompt')), findsOneWidget);
    expect(find.byKey(const Key('practice')), findsNothing);
    expect(find.byKey(const Key('level-board-frame')), findsOneWidget);
    expect(find.byType(GhostMovementPreviewLayer), findsOneWidget);
    expect(find.byKey(const Key('tutorial-budget')), findsOneWidget);
    expect(_promptText(tester), 'Select the green piece.');
    expect(TutorialStore.forDirectory(directory).load().started, isTrue);
    expect(
      File('${directory.path}/practice-identity.json').existsSync(),
      isTrue,
    );
  });

  testWidgets(
    'first launch skip persists and does not write practice records',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync('pzd74-skip');
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(directory));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('tutorial-prompt')), findsOneWidget);

      await tester.tap(find.byKey(const Key('tutorial-skip')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('practice')), findsOneWidget);
      expect(TutorialStore.forDirectory(directory).load().skipped, isTrue);

      final recordFiles = directory.listSync().where((entity) {
        final name = entity.uri.pathSegments.last;
        return name.contains('practice-record') ||
            name.contains('practice_record') ||
            name.startsWith('practice-') &&
                name.endsWith('.json') &&
                name != 'practice-identity.json';
      }).toList();
      expect(recordFiles, isEmpty);
      expect(
        File('${directory.path}/ad_frequency_v1.json').existsSync(),
        isFalse,
      );
    },
  );

  testWidgets('incomplete tutorial restarts from the beginning', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd74-resume');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(directory, locale: const Locale('tr')));
    await _pumpFrames(tester);
    expect(_promptText(tester), 'Yeşil taşı seç.');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    await tester.pumpWidget(_app(directory, locale: const Locale('tr')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('tutorial-prompt')), findsOneWidget);
    expect(_promptText(tester), 'Yeşil taşı seç.');
    expect(find.text('1 / 3'), findsOneWidget);
  });

  testWidgets('settings replay opens tutorial without requiring login', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd74-replay');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    TutorialStore.forDirectory(directory).markCompleted();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(directory, locale: const Locale('tr')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('tutorial-prompt')), findsNothing);
    await tester.tap(find.byKey(const Key('settings')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('settings-how-to-play')), findsOneWidget);
    expect(find.byKey(const Key('settings-sound')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-how-to-play')));
    await _pumpFrames(tester);
    expect(_promptText(tester), 'Yeşil taşı seç.');
    await tester.tap(find.byKey(const Key('tutorial-skip')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('settings-how-to-play')), findsOneWidget);
    expect(TutorialStore.forDirectory(directory).load().completed, isTrue);
  });

  testWidgets('small screen keeps skip and prompt visible', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd74-small');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(directory));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('tutorial-skip')), findsOneWidget);
    expect(find.byKey(const Key('tutorial-prompt')), findsOneWidget);
    expect(find.byKey(const Key('play-board')), findsOneWidget);
    expect(find.byKey(const Key('level-board-frame')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('offer-tray-frame'))).height,
      152,
    );
  });

  test('pinned tutorial session keeps one board across guided moves', () {
    final session = GameSession();
    addTearDown(session.dispose);
    expect(
      session.startPinnedTutorialRound(
        board: kTutorialFixture.state,
        queueSeed: kTutorialFixture.queueSeed,
        guidedOfferIndex: kTutorialFixture.moves.first.offerIndex,
        guidedTap: kTutorialFixture.moves.first.tap,
      ),
      isTrue,
    );
    final generation = session.view.generation;
    var previousScore = 0;
    for (var i = 0; i < kTutorialFixture.moves.length; i++) {
      final move = kTutorialFixture.moves[i];
      session.selectOffer((move.offerIndex + 1) % 3);
      expect(session.view.selectedOfferIndex, isNull);
      session.selectOffer(move.offerIndex);
      expect(session.view.selectedOfferIndex, move.offerIndex);
      expect(session.submitTap(Coordinate(row: 2, column: 0)), isFalse);
      expect(session.submitTap(move.tap), isTrue);
      expect(session.view.generation, generation);
      expect(
        session.view.activeScript!.applied.cumulativeComboByWave,
        move.expectedCumulative,
      );
      session.completeResolution(
        generation: session.view.generation,
        resolutionId: session.view.activeResolutionId,
      );
      expect(session.view.score, move.expectedScore);
      expect(session.view.score, greaterThan(previousScore));
      expect(session.view.canonicalState!.turnsUsed, i + 1);
      previousScore = session.view.score;
      if (i < kTutorialFixture.moves.length - 1) {
        final next = kTutorialFixture.moves[i + 1];
        session.setTutorialGuide(
          guidedOfferIndex: next.offerIndex,
          guidedTap: next.tap,
        );
      }
    }
  });

  test('turkish and english completion copy stay aligned', () {
    const tr = TournamentCopy(Locale('tr'));
    const en = TournamentCopy(Locale('en'));
    expect(tr.tutorialReadyTitle, 'Hazırsın!');
    expect(tr.tutorialStartPractice, 'Pratiğe başla');
    expect(en.tutorialReadyTitle, 'You’re ready!');
    expect(en.tutorialStartPractice, 'Start Practice');
    expect(tr.tutorialSelectFinale, 'Final için mor elması seç.');
    expect(
      en.tutorialSelectFinale,
      'Select the purple diamond for the finale.',
    );
    expect(tr.tutorialSelectCombo, 'Combo için yeşil taşı seç.');
    expect(
      tr.tutorialExplainFirst,
      'Üç taşı eşleştirerek ilk patlamanı gerçekleştirdin!',
    );
    expect(
      tr.tutorialExplainChain,
      'Harika! İlk patlamanın ardından yeni bir eşleşme daha oluştu.',
    );
    expect(
      tr.tutorialExplainAdvanced,
      'Muhteşem! Zincirleme patlamalarla combo seviyeni yükselttin!',
    );
    expect(tr.tutorialContinue, 'DEVAM');
    expect(en.tutorialContinue, 'CONTINUE');
  });

  test('tutorial source reuses Practice board chrome', () {
    final tutorial = File('lib/tutorial/tutorial_flow.dart').readAsStringSync();
    final practice = File('lib/tournament/practice_flow.dart')
        .readAsStringSync();
    final board = File(
      'lib/presentation/game/board/game_board_level_frame.dart',
    ).readAsStringSync();
    expect(tutorial.contains('CelestialPlayBoard'), isTrue);
    expect(tutorial.contains('hideLeagueFrame: true'), isFalse);
    expect(tutorial.contains('allowGhostPreview: false'), isFalse);
    expect(tutorial.contains('height: 152'), isTrue);
    expect(practice.contains('height: 152'), isTrue);
    expect(tutorial.contains('HudScoreReadout'), isTrue);
    expect(practice.contains('HudScoreReadout'), isTrue);
    expect(board.contains('widget.guidedTap == null'), isFalse);
    expect(board.contains('ClipPath'), isFalse);
    expect(tutorial.contains('tutorial-continue'), isTrue);
    expect(tutorial.contains('Duration(milliseconds: 1600)'), isFalse);
    expect(tutorial.contains('Timer('), isFalse);
    expect(tutorial.contains('designWidth = 195.0'), isTrue);
    expect(tutorial.contains('designHeight = 100.0'), isTrue);
    expect(tutorial.contains('GameTokens.accent'), isTrue);
  });

  testWidgets('DEVAM stays under the explanation and above spawn', (
    tester,
  ) async {
    const sizes = <Size>[
      Size(320, 568),
      Size(375, 667),
      Size(390, 844),
      Size(430, 932),
    ];
    for (final size in sizes) {
      final directory = Directory.systemTemp.createTempSync('pzd74-layout');
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(directory, locale: const Locale('tr')));
      await _pumpFrames(tester);
      expect(find.byKey(const Key('tutorial-continue')), findsNothing);
      expect(
        tester.getSize(find.byKey(const Key('offer-tray-frame'))).height,
        152,
      );

      final move = kTutorialFixture.moves.first;
      await tester.tap(find.byKey(ValueKey('offer-slot-${move.offerIndex}')));
      await tester.pump();
      await tester.tap(
        find.byKey(ValueKey('board-ink-${move.tap.row}-${move.tap.column}')),
      );
      await tester.pump();

      var sawContinue = false;
      for (var i = 0; i < 360; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        final explaining =
            find.byKey(const Key('tutorial-prompt')).evaluate().isNotEmpty &&
            _promptText(tester) ==
                'Üç taşı eşleştirerek ilk patlamanı gerçekleştirdin!';
        if (!explaining) {
          expect(find.byKey(const Key('tutorial-continue')), findsNothing);
        }
        if (explaining &&
            find.byKey(const Key('tutorial-continue')).evaluate().isNotEmpty) {
          sawContinue = true;
          break;
        }
      }
      expect(sawContinue, isTrue, reason: 'DEVAM missing at $size');
      _expectContinueLayout(tester);

      await tester.pump(const Duration(seconds: 3));
      expect(find.byKey(const Key('tutorial-continue')), findsOneWidget);
      expect(
        _promptText(tester),
        'Üç taşı eşleştirerek ilk patlamanı gerçekleştirdin!',
      );
      expect(find.text('Combo için yeşil taşı seç.'), findsNothing);

      await tester.tap(find.byKey(const Key('tutorial-continue')));
      await tester.pump();
      expect(find.byKey(const Key('tutorial-continue')), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_promptText(tester), 'Combo için yeşil taşı seç.');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('three guided moves complete on the real board', (tester) async {
    final directory = Directory.systemTemp.createTempSync('pzd74-play');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final flutterErrors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      flutterErrors.add(details);
      previousOnError?.call(details);
    };
    addTearDown(() {
      FlutterError.onError = previousOnError;
    });

    await tester.pumpWidget(_app(directory, locale: const Locale('tr')));
    await _pumpFrames(tester);
    expect(_promptText(tester), 'Yeşil taşı seç.');
    expect(find.byKey(const Key('play-board')), findsOneWidget);
    final boardElement = tester.element(find.byKey(const Key('play-board')));

    Future<
      ({
        List<String> headlines,
        bool rowEntry,
        bool lightning,
        int score,
        String explanation,
      })
    >
    playGuidedMove(
      TutorialMove move, {
      required String explanation,
      required String nextPrompt,
      required bool lastMove,
    }) async {
      expect(find.byKey(const Key('tutorial-continue')), findsNothing);
      await tester.tap(find.byKey(ValueKey('offer-slot-${move.offerIndex}')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(GhostMovementPreviewLayer), findsOneWidget);
      await tester.tap(
        find.byKey(ValueKey('board-ink-${move.tap.row}-${move.tap.column}')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final headlines = <String>[];
      var rowEntry = false;
      var lightning = false;
      var sawExplanation = false;
      var settled = false;
      var score = 0;
      for (var i = 0; i < 360; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('play-board')), findsOneWidget);
        expect(
          tester.element(find.byKey(const Key('play-board'))),
          same(boardElement),
        );
        for (final headline in const [
          'BRAVO!',
          'HARİKA!',
          'EFSANE!',
          'İNANILMAZ!',
        ]) {
          if (find.text(headline).evaluate().isNotEmpty &&
              (headlines.isEmpty || headlines.last != headline)) {
            headlines.add(headline);
          }
        }
        if (find
                .byKey(const ValueKey('celestial-queue-flight-1'))
                .evaluate()
                .isNotEmpty ||
            find
                .byKey(const ValueKey('celestial-queue-flight-new'))
                .evaluate()
                .isNotEmpty) {
          rowEntry = true;
        }
        if (find
            .byKey(const Key('celestial-combo-atmosphere'))
            .evaluate()
            .isNotEmpty) {
          lightning = true;
        }
        final scoreText = tester
            .widget<Text>(find.byKey(const Key('tutorial-score')))
            .data;
        score = int.tryParse(scoreText ?? '') ?? score;
        final explaining =
            find.byKey(const Key('tutorial-prompt')).evaluate().isNotEmpty &&
            _promptText(tester) == explanation;
        if (explaining) {
          sawExplanation = true;
        } else {
          expect(
            find.byKey(const Key('tutorial-continue')),
            findsNothing,
            reason: 'DEVAM appeared before the explanation settled',
          );
        }
        if (lastMove &&
            sawExplanation &&
            find
                .byKey(const Key('tutorial-ready-title'))
                .evaluate()
                .isNotEmpty) {
          settled = true;
          break;
        }
        if (!lastMove &&
            sawExplanation &&
            find.byKey(const Key('tutorial-continue')).evaluate().isNotEmpty) {
          settled = true;
          break;
        }
      }
      expect(settled, isTrue, reason: 'move did not finish resolving');
      expect(sawExplanation, isTrue, reason: 'missing post-move explanation');
      expect(rowEntry, isTrue);
      expect(_promptText(tester), explanation);

      await tester.pump(const Duration(seconds: 3));
      expect(_promptText(tester), explanation);
      if (!lastMove) {
        expect(find.text(nextPrompt), findsNothing);
      }

      if (lastMove) {
        expect(find.byKey(const Key('tutorial-continue')), findsNothing);
        expect(find.byKey(const Key('tutorial-ready-title')), findsOneWidget);
      } else {
        expect(find.byKey(const Key('tutorial-continue')), findsOneWidget);
        expect(find.text('DEVAM'), findsOneWidget);
        _expectContinueLayout(tester);
        await tester.tap(find.byKey(const Key('tutorial-continue')));
        await tester.pump();
        expect(find.byKey(const Key('tutorial-continue')), findsNothing);
        await tester.pump(const Duration(milliseconds: 300));
        expect(_promptText(tester), nextPrompt);
        expect(find.byKey(const Key('tutorial-continue')), findsNothing);
      }
      return (
        headlines: headlines,
        rowEntry: rowEntry,
        lightning: lightning,
        score: score,
        explanation: explanation,
      );
    }

    final move1 = await playGuidedMove(
      kTutorialFixture.moves[0],
      explanation: 'Üç taşı eşleştirerek ilk patlamanı gerçekleştirdin!',
      nextPrompt: 'Combo için yeşil taşı seç.',
      lastMove: false,
    );
    expect(move1.headlines, isEmpty);
    expect(move1.score, 300);
    expect(find.text('2 / 3'), findsOneWidget);

    final move2 = await playGuidedMove(
      kTutorialFixture.moves[1],
      explanation:
          'Harika! İlk patlamanın ardından yeni bir eşleşme daha oluştu.',
      nextPrompt: 'Final için mor elması seç.',
      lastMove: false,
    );
    expect(move2.headlines, ['BRAVO!']);
    expect(move2.score, 1200);
    expect(find.text('3 / 3'), findsOneWidget);

    final move3 = await playGuidedMove(
      kTutorialFixture.moves[2],
      explanation:
          'Muhteşem! Zincirleme patlamalarla combo seviyeni yükselttin!',
      nextPrompt: 'Hazırsın!',
      lastMove: true,
    );
    expect(move3.headlines, ['BRAVO!', 'HARİKA!', 'EFSANE!', 'İNANILMAZ!']);
    expect(move3.lightning, isTrue);
    expect(move3.score, 5700);
    expect(find.byKey(const Key('play-board')), findsOneWidget);
    expect(find.byKey(const Key('tutorial-ready-title')), findsOneWidget);
    expect(find.text('Hazırsın!'), findsOneWidget);
    expect(
      find.text('Taşları eşleştir, combo yap ve yeni fırsatları keşfet.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('tutorial-start-practice')));
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('practice-title')), findsOneWidget);
    expect(find.byKey(const Key('tutorial-ready-title')), findsNothing);
    expect(TutorialStore.forDirectory(directory).load().completed, isTrue);
    expect(flutterErrors, isEmpty);
  });
}
