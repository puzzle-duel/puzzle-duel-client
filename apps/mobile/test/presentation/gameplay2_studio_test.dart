import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_screen.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('studio session generates COE board at UAT occupancy', () {
    final session = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      backgroundGeneration: false,
    );
    addTearDown(session.dispose);
    expect(session.loadError, isNull);
    expect(session.state, isNotNull);
    expect(session.metrics.targetOccupied, 16);
    expect(session.metrics.occupied, session.metrics.targetOccupied);
  });

  test('hand scenario board loads without COE', () {
    final session = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      backgroundGeneration: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.specialWild);
    expect(session.state, isNotNull);
    expect(session.state!.boardSize, 5);
  });

  test('demo move executes verified cascade_3 placement + SFX plan', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade3);
    session.applySuggestedTap(reducedMotion: true);
    expect(session.inputLocked, isFalse);
    expect(session.metrics.lastWaveCount, 3);
    expect(session.metrics.score, 1800);
    expect(session.metrics.lastBonusThisMove, 1);
    expect(audio.events, contains(Gameplay2SfxId.place));
    expect(audio.events, isNot(contains(Gameplay2SfxId.combo)));
    expect(audio.director.scheduledVoiceLog, isEmpty);
    expect(audio.director.pendingVoice, isNull);
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
    expect(audio.events, contains(Gameplay2SfxId.bonus));
  });

  test('special activation fixtures produce expected SFX ids in plan', () {
    for (final id in [
      Gameplay2UatScenarioId.specialWild,
      Gameplay2UatScenarioId.specialBomb,
      Gameplay2UatScenarioId.specialLightning,
      Gameplay2UatScenarioId.specialMultiplier,
    ]) {
      final applied = applyGameplay2UatDemoMove(id)!;
      final timeline = buildGameplay2Timeline(
        generation: 1,
        resolutionId: 1,
        applied: applied,
        offerIndex: 0,
      );
      final plan = sfxPlanFor(timeline);
      expect(plan, contains(Gameplay2SfxId.place));
      expect(plan, contains(Gameplay2SfxId.clearWave1));
      expect(plan, isNot(contains(Gameplay2SfxId.clear)));
      if (id == Gameplay2UatScenarioId.specialWild) {
        expect(plan, contains(Gameplay2SfxId.wild));
      }
      if (id == Gameplay2UatScenarioId.specialBomb) {
        expect(plan, contains(Gameplay2SfxId.bomb));
      }
      if (id == Gameplay2UatScenarioId.specialLightning) {
        expect(plan, contains(Gameplay2SfxId.lightning));
      }
      if (id == Gameplay2UatScenarioId.specialMultiplier) {
        expect(plan, contains(Gameplay2SfxId.multiplier));
      }
    }
  });

  Future<void> pumpStudio(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: const TournamentLocale(
          locale: Locale('en'),
          child: Gameplay2StudioScreen(),
        ),
      ),
    );
    // Background COE + avoid pumpAndSettle (spinner / audio prepare).
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byKey(const Key('gameplay2-board')).evaluate().isNotEmpty) {
        break;
      }
    }
  }

  testWidgets('Gameplay2 Studio smoke: board+tray visible, debug collapsible', (
    tester,
  ) async {
    final view = tester.view;
    view.physicalSize = const Size(800, 3600);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);

    await pumpStudio(tester);

    expect(find.byKey(const Key('gameplay2-studio-scaffold')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-metrics-tile')), findsOneWidget);
    expect(find.byKey(const Key('settings-gameplay2-studio')), findsNothing);
    expect(find.byKey(const Key('gameplay2-regenerate')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-board')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-audio-tile')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('gameplay2-audio-tile')));
    await tester.tap(find.byKey(const Key('gameplay2-audio-tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const Key('gameplay2-audio-mode-combined')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('gameplay2-audio-mode-celestial')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('gameplay2-audio-voice-enabled')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('gameplay2-audio-ducking')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-preview-place')), findsOneWidget);
    expect(find.textContaining('not engine verification'), findsWidgets);
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('gameplay2-audio-mode-celestial')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const Key('gameplay2-audio-voice-enabled')),
          )
          .value,
      isFalse,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const Key('gameplay2-audio-ducking')),
          )
          .onChanged,
      isNull,
    );

    await tester.scrollUntilVisible(
      find.byKey(const Key('gameplay2-haptic-tile')),
      240,
      scrollable: find.ancestor(
        of: find.byKey(const Key('gameplay2-audio-tile')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const Key('gameplay2-haptic-tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('gameplay2-haptic-mode-progressive')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const Key('gameplay2-haptic-preview-1')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-haptic-preview-5')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-haptic-intensity')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('gameplay2-impact-tile')),
      240,
      scrollable: find.ancestor(
        of: find.byKey(const Key('gameplay2-haptic-tile')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(const Key('gameplay2-impact-tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const Key('gameplay2-impact-celestial')),
          )
          .selected,
      isTrue,
    );
    expect(find.byKey(const Key('gameplay2-impact-legacy')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-impact-preview-5')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-impact-sequence')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-impact-reduced')), findsOneWidget);

    // Diff controls live in collapsed debug drawer.
    expect(find.byKey(const Key('gameplay2-diff-easy')), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const Key('gameplay2-metrics-tile')),
      240,
      scrollable: find.ancestor(
        of: find.byKey(const Key('gameplay2-haptic-tile')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('gameplay2-metrics-tile')));
    await tester.tap(find.byKey(const Key('gameplay2-metrics-tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('gameplay2-diff-easy')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-special-previews')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-preview-wild')), findsOneWidget);
    expect(find.byKey(const Key('gameplay2-preview-bomb')), findsOneWidget);
    expect(
      find.byKey(const Key('gameplay2-preview-lightning')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('gameplay2-preview-multiplier')),
      findsOneWidget,
    );
  });

  testWidgets(
    'quiet game end shows one result banner and does not navigate away',
    (tester) async {
      final view = tester.view;
      view.physicalSize = const Size(800, 1600);
      view.devicePixelRatio = 1;
      addTearDown(view.resetPhysicalSize);
      addTearDown(view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          builder: (context, child) {
            final data = MediaQuery.of(context);
            return MediaQuery(
              data: data.copyWith(disableAnimations: true),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const TournamentLocale(
            locale: Locale('en'),
            child: Gameplay2StudioScreen(),
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const Key('gameplay2-board')).evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const Key('gameplay2-quiet-terminal')), findsOneWidget);
      await tester.tap(find.byKey(const Key('gameplay2-quiet-terminal')));
      await tester.pump();
      expect(
        find.byKey(const Key('gameplay2-terminal-presentation')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('gameplay2-studio-scaffold')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('gameplay2-board')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1200));
    },
  );
}
