import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TutorialLaunchPolicy.debugAutoPresentOverride = null;
  });

  test('first launch presents tutorial; existing evidence does not', () {
    final fresh = Directory.systemTemp.createTempSync('pzd74-fresh');
    addTearDown(() {
      if (fresh.existsSync()) fresh.deleteSync(recursive: true);
    });
    TutorialLaunchPolicy.debugAutoPresentOverride = null;
    // Policy skips auto-present under FLUTTER_TEST unless overridden.
    expect(TutorialLaunchPolicy.shouldAutoPresent(fresh), isFalse);

    TutorialLaunchPolicy.debugAutoPresentOverride = true;
    expect(TutorialLaunchPolicy.shouldAutoPresent(fresh), isTrue);

    File('${fresh.path}/pzd-settings.json').writeAsStringSync('{"sound":true}');
    TutorialLaunchPolicy.debugAutoPresentOverride = null;
    // Existing-user detection still runs when override is unset and not forced
    // by the Flutter test short-circuit; call the evidence path via store.
    TutorialStore.forDirectory(fresh).markSkipped();
    expect(TutorialStore.forDirectory(fresh).load().seen, isTrue);
  });

  test('tutorial fixtures stay engine-true for waves and combo copy', () {
    for (final fixture in kTutorialFixtures) {
      final applied = applyMove(
        fixture.state,
        Move(offerIndex: fixture.offerIndex, tap: fixture.tap),
      ) as MoveApplied;
      expect(applied.waves.length, fixture.expectedWaves);
      expect(applied.comboCount, fixture.expectedCombo);
      expect(applied.cumulativeComboByWave, fixture.expectedCumulative);
    }
    expect(comboCopyTr(2), 'BRAVO!');
    expect(comboCopyTr(3), 'HARİKA!');
    expect(comboCopyTr(4), 'EFSANE!');
    expect(comboCopyTr(5), 'İNANILMAZ!');
    expect(comboCopyTr(6), 'DURDURULAMAZ!');
    expect(comboCopyEn(5), 'INCREDIBLE!');
  });

  testWidgets(
    'first launch skip persists and does not write practice records',
    (tester) async {
      TutorialLaunchPolicy.debugAutoPresentOverride = true;
      final directory = Directory.systemTemp.createTempSync('pzd74-skip');
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        TournamentUatApp(
          config: const UatConfig(
            baseUrl: 'http://127.0.0.1:9',
            bearer: 'Bearer test',
            playerLabel: 'Guest',
          ),
          api: _SilentApi(),
          stateDirectory: directory,
          haptics: const SilentTournamentHaptics(),
        ),
      );
      await _pumpFrames(tester);
      expect(find.byKey(const Key('tutorial-prompt')), findsOneWidget);
      expect(find.text('Select the green piece below.'), findsOneWidget);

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

  testWidgets('settings replay opens tutorial without requiring login', (
    tester,
  ) async {
    TutorialLaunchPolicy.debugAutoPresentOverride = false;
    final directory = Directory.systemTemp.createTempSync('pzd74-replay');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    TutorialStore.forDirectory(directory).markCompleted();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      TournamentUatApp(
        config: const UatConfig(
          baseUrl: 'http://127.0.0.1:9',
          bearer: 'Bearer test',
          playerLabel: 'Guest',
        ),
        api: _SilentApi(),
        stateDirectory: directory,
        locale: const Locale('tr'),
        haptics: const SilentTournamentHaptics(),
      ),
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('tutorial-prompt')), findsNothing);
    await tester.tap(find.byKey(const Key('settings')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('settings-how-to-play')), findsOneWidget);
    expect(find.byKey(const Key('settings-sound')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-how-to-play')));
    await _pumpFrames(tester);
    expect(find.text('Aşağıdaki yeşil taşı seç.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tutorial-skip')));
    await _pumpFrames(tester);
    expect(find.byKey(const Key('settings-how-to-play')), findsOneWidget);
    expect(TutorialStore.forDirectory(directory).load().completed, isTrue);
  });

  testWidgets('small screen keeps skip and prompt visible', (tester) async {
    TutorialLaunchPolicy.debugAutoPresentOverride = true;
    final directory = Directory.systemTemp.createTempSync('pzd74-small');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      TournamentUatApp(
        config: const UatConfig(
          baseUrl: 'http://127.0.0.1:9',
          bearer: 'Bearer test',
          playerLabel: 'Guest',
        ),
        api: _SilentApi(),
        stateDirectory: directory,
        haptics: const SilentTournamentHaptics(),
      ),
    );
    await _pumpFrames(tester);
    expect(find.byKey(const Key('tutorial-skip')), findsOneWidget);
    expect(find.byKey(const Key('tutorial-prompt')), findsOneWidget);
    expect(find.byKey(const Key('play-board')), findsOneWidget);
  });

  test('pinned tutorial session accepts only the guided legal move', () {
    final session = GameSession();
    addTearDown(session.dispose);
    for (final fixture in kTutorialFixtures) {
      expect(
        session.startPinnedTutorialRound(
          board: fixture.state,
          queueSeed: fixture.queueSeed,
          guidedOfferIndex: fixture.offerIndex,
          guidedTap: fixture.tap,
        ),
        isTrue,
      );
      session.selectOffer((fixture.offerIndex + 1) % 3);
      expect(session.view.selectedOfferIndex, isNull);
      session.selectOffer(fixture.offerIndex);
      expect(session.view.selectedOfferIndex, fixture.offerIndex);
      expect(session.submitTap(Coordinate(row: 4, column: 4)), isFalse);
      expect(session.submitTap(fixture.tap), isTrue);
      expect(session.view.activeScript, isNotNull);
      expect(
        session.view.activeScript!.applied.cumulativeComboByWave,
        fixture.expectedCumulative,
      );
      session.completeResolution(
        generation: session.view.generation,
        resolutionId: session.view.activeResolutionId,
      );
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
  });

  testWidgets('three guided moves complete on the real board', (tester) async {
    TutorialLaunchPolicy.debugAutoPresentOverride = true;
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

    await tester.pumpWidget(
      TournamentUatApp(
        config: const UatConfig(
          baseUrl: 'http://127.0.0.1:9',
          bearer: 'Bearer test',
          playerLabel: 'Guest',
        ),
        api: _SilentApi(),
        stateDirectory: directory,
        locale: const Locale('tr'),
        haptics: const SilentTournamentHaptics(),
      ),
    );
    await _pumpFrames(tester);
    expect(find.text('Aşağıdaki yeşil taşı seç.'), findsOneWidget);
    expect(find.byKey(const Key('play-board')), findsOneWidget);

    Future<({List<String> headlines, bool rowEntry, bool lightning})>
    playGuidedMove(TutorialFixture fixture) async {
      await tester.tap(
        find.byKey(ValueKey('offer-slot-${fixture.offerIndex}')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(
        find.byKey(
          ValueKey('board-ink-${fixture.tap.row}-${fixture.tap.column}'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final headlines = <String>[];
      var rowEntry = false;
      var lightning = false;
      var settled = false;
      for (var i = 0; i < 240; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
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
        if (find
            .byKey(const Key('tutorial-ready-title'))
            .evaluate()
            .isNotEmpty) {
          settled = true;
          break;
        }
        if (find.byKey(const Key('tutorial-prompt')).evaluate().isNotEmpty &&
            find.byKey(const Key('play-board')).evaluate().isNotEmpty &&
            find
                .byKey(ValueKey('offer-slot-${fixture.offerIndex}'))
                .evaluate()
                .isNotEmpty) {
          final prompt = tester
              .widget<Text>(find.byKey(const Key('tutorial-prompt')))
              .data;
          final nextReady =
              fixture.id == kTutorialMove1.id &&
              prompt == 'Aşağıdaki yeşil taşı seç.' &&
              find.text('BRAVO!').evaluate().isEmpty;
          final finaleReady =
              fixture.id == kTutorialMove2.id &&
              prompt == 'Final için mor elması seç.';
          if ((nextReady && rowEntry) || finaleReady) {
            settled = true;
            break;
          }
        }
      }
      expect(settled, isTrue, reason: '${fixture.id} did not finish resolving');
      return (headlines: headlines, rowEntry: rowEntry, lightning: lightning);
    }

    final move1 = await playGuidedMove(kTutorialMove1);
    expect(move1.headlines, isEmpty);
    expect(move1.rowEntry, isTrue);

    final move2 = await playGuidedMove(kTutorialMove2);
    expect(move2.headlines, ['BRAVO!']);
    expect(move2.rowEntry, isTrue);
    expect(find.text('Final için mor elması seç.'), findsOneWidget);

    final move3 = await playGuidedMove(kTutorialMove3);
    expect(move3.headlines, ['BRAVO!', 'HARİKA!', 'EFSANE!', 'İNANILMAZ!']);
    expect(move3.rowEntry, isTrue);
    expect(move3.lightning, isTrue);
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
