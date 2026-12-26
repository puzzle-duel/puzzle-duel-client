import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_atmosphere_studio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('combo thresholds route 4× 5× and 6×+ only', () {
    expect(atmosphereKindForCombo(1), CelestialAtmosphereKind.none);
    expect(atmosphereKindForCombo(2), CelestialAtmosphereKind.none);
    expect(atmosphereKindForCombo(3), CelestialAtmosphereKind.none);
    expect(atmosphereKindForCombo(4), CelestialAtmosphereKind.divinePulse);
    expect(
      atmosphereKindForCombo(5),
      CelestialAtmosphereKind.celestialLightning,
    );
    expect(atmosphereKindForCombo(6), CelestialAtmosphereKind.divineSiren);
    expect(atmosphereKindForCombo(8), CelestialAtmosphereKind.divineSiren);
  });

  test('escalation replaces the single effect and siren does not queue', () {
    var ledger = AtmosphereLedger.empty;
    final steps = <AtmosphereCue>[];
    for (final combo in [4, 5, 6, 7, 8]) {
      final decision = decideAtmosphereEvent(
        ledger: ledger,
        eventKey: 'g|r|$combo',
        combo: combo,
        reducedMotion: false,
      );
      expect(decision, isNotNull);
      ledger = decision!.ledger;
      steps.add(decision.cue!);
    }
    expect(steps.map((cue) => cue.kind).toList(), [
      CelestialAtmosphereKind.divinePulse,
      CelestialAtmosphereKind.celestialLightning,
      CelestialAtmosphereKind.divineSiren,
      CelestialAtmosphereKind.divineSiren,
      CelestialAtmosphereKind.divineSiren,
    ]);
    expect(steps[1].action, AtmosphereAction.takeover);
    expect(steps[1].fromKind, CelestialAtmosphereKind.divinePulse);
    expect(steps[2].action, AtmosphereAction.takeover);
    expect(steps[3].action, AtmosphereAction.reinforce);
    expect(steps[4].action, AtmosphereAction.reinforce);
    expect(ledger.kind, CelestialAtmosphereKind.divineSiren);
    expect(
      ledger.durationMs,
      lessThanOrEqualTo(CelestialMotion.sirenDurationCapMs),
    );
    expect(ledger.durationMs, greaterThan(CelestialMotion.divineSirenMs));
    expect(ledger.intensity, lessThanOrEqualTo(1.15));
    expect(ledger.seen, hasLength(5));
  });

  test('the same cascade event is not applied twice', () {
    final first = decideAtmosphereEvent(
      ledger: AtmosphereLedger.empty,
      eventKey: '7|9|2',
      combo: 5,
      reducedMotion: false,
    )!;
    final again = decideAtmosphereEvent(
      ledger: first.ledger,
      eventKey: '7|9|2',
      combo: 6,
      reducedMotion: false,
    );
    expect(again, isNull);
    expect(first.cue!.kind, CelestialAtmosphereKind.celestialLightning);
    expect(first.ledger.serial, 1);
  });

  test('one wave that lands on 6× starts siren once', () {
    final decision = decideAtmosphereEvent(
      ledger: AtmosphereLedger.empty,
      eventKey: '1|1|1',
      combo: 6,
      reducedMotion: false,
    )!;
    expect(decision.cue!.action, AtmosphereAction.start);
    expect(decision.cue!.kind, CelestialAtmosphereKind.divineSiren);
    expect(decision.ledger.serial, 1);
  });

  test('a lower tier does not downgrade an active effect', () {
    final pulse = decideAtmosphereEvent(
      ledger: AtmosphereLedger.empty,
      eventKey: 'a',
      combo: 4,
      reducedMotion: false,
    )!;
    final lower = decideAtmosphereEvent(
      ledger: pulse.ledger,
      eventKey: 'b',
      combo: 3,
      reducedMotion: false,
    )!;
    expect(lower.cue, isNull);
    expect(lower.ledger.kind, CelestialAtmosphereKind.divinePulse);
  });

  test('seen identities stay capped', () {
    var ledger = AtmosphereLedger.empty;
    for (var i = 0; i < 40; i++) {
      final decision = decideAtmosphereEvent(
        ledger: ledger,
        eventKey: 'wave-$i',
        combo: 6,
        reducedMotion: false,
      );
      expect(decision, isNotNull);
      ledger = decision!.ledger;
    }
    expect(ledger.seen.length, lessThanOrEqualTo(AtmosphereLedger.seenCap));
    expect(ledger.kind, CelestialAtmosphereKind.divineSiren);
  });

  test('tuning stays inside the studio bounds', () {
    final tuning = const CelestialAtmosphereTuning(
      durationScale: 4,
      glowScale: 0,
      particleScale: 9,
    ).clamped();
    expect(tuning.durationScale, 1.25);
    expect(tuning.glowScale, 0.45);
    expect(tuning.particleScale, 1);
    expect(
      atmosphereDurationMs(
        CelestialAtmosphereKind.divinePulse,
        reducedMotion: true,
        durationScale: 1.25,
      ),
      CelestialMotion.reducedAtmosphereMs,
    );
    expect(
      atmosphereParticleBudget(
        CelestialAtmosphereKind.divineSiren,
        reducedMotion: true,
        particleScale: 1,
      ),
      0,
    );
  });

  test('reduced motion is a short static glow', () {
    expect(pulseTravel(0.4, reducedMotion: true), 0);
    expect(pulseTravel(0.4, reducedMotion: false), greaterThan(0));
    final heads = pulseHeads(width: 300, t: 0.5, reducedMotion: true);
    expect(heads.left, 150);
    expect(heads.right, 150);
    expect(sirenUnit(0.4, index: 0, reducedMotion: true), 0.28);
    expect(sirenUnit(0.4, index: 1, reducedMotion: true), 0.72);
    _expectUnimodal((t) => atmosphereEnvelope(t, reducedMotion: true));
    _expectUnimodal((t) => atmosphereEnvelope(t, reducedMotion: false));
    for (var i = 3; i <= 12; i++) {
      expect(
        atmosphereEnvelope(i / 20, reducedMotion: false),
        greaterThan(0.2),
      );
    }
  });

  test('pulse is symmetric and lightning stays in the upper band', () {
    final heads = pulseHeads(width: 390, t: 0.5, reducedMotion: false);
    expect(heads.left + heads.right, closeTo(390, 0.001));
    expect(heads.left, lessThan(195));
    final channel = celestialLightningChannel();
    expect(_strictlyAlternating(channel), isFalse);
    for (final point in channel) {
      expect(point.dy, inInclusiveRange(0, 0.42));
    }
    for (final branch in celestialLightningBranches()) {
      for (final point in branch) {
        expect(point.dy, lessThanOrEqualTo(0.74));
      }
    }
  });

  test('siren lights stay out of phase and out of police colors', () {
    final left = sirenUnit(0.2, index: 0, reducedMotion: false);
    final right = sirenUnit(0.2, index: 1, reducedMotion: false);
    expect(left, isNot(closeTo(right, 0.02)));
    expect(left + right, closeTo(1, 0.001));
    for (final color in CelestialSirenPalette.colors) {
      expect(color.b, lessThanOrEqualTo(color.r));
    }
  });

  test('takeover layers do not add into a full-screen flash', () {
    for (var envelope = 0.0; envelope <= 1; envelope += 0.25) {
      for (var ghost = 0.0; ghost <= 0.4; ghost += 0.1) {
        final current = atmosphereCurrentOpacity(
          envelope: envelope,
          intensity: 1.15,
          ghost: ghost,
        );
        expect(current + ghost, lessThanOrEqualTo(0.92 + 1e-9));
        expect(current, lessThanOrEqualTo(0.92));
      }
    }
    expect(atmosphereGhostOpacity(0), lessThanOrEqualTo(0.4));
    expect(atmosphereGhostOpacity(1), 0);
  });

  test('5×5 6×6 and 7×7 start under the navigation bar', () {
    const screen = Size(390, 844);
    const statusBar = 59.0;
    const homeIndicator = 34.0;
    const navigationBarBottom = 111.0;
    final field = Size(
      screen.width,
      screen.height -
          statusBar -
          homeIndicator -
          (navigationBarBottom - statusBar),
    );
    const comboAnchor = statusBar + 116 + 360 / 2;
    expect(
      atmosphereAnchoredBelowNavigation(
        fieldTop: navigationBarBottom,
        navigationBarBottom: navigationBarBottom,
        statusBarBottom: statusBar,
      ),
      isTrue,
    );
    expect(navigationBarBottom, greaterThan(statusBar));
    final bands = [
      for (final size in [5, 6, 7])
        atmosphereBandHeight(field, boardSize: size),
    ];
    expect(bands.toSet(), hasLength(1));
    for (final size in [5, 6, 7]) {
      expect(
        atmosphereBandClearsComboAnchor(
          field: field,
          fieldTop: navigationBarBottom,
          comboAnchor: comboAnchor,
          boardSize: size,
        ),
        isTrue,
      );
    }
    final channelBottom = _deepest(celestialLightningChannel());
    final forkBottom = _deepest([
      for (final branch in celestialLightningBranches()) ...branch,
    ]);
    expect(channelBottom, greaterThan(0));
    expect(forkBottom, greaterThan(channelBottom));
  });

  test('atmosphere clocks do not extend row entry or score flight', () {
    expect(CelestialMotion.zAxisMs, 100);
    expect(CelestialMotion.yAxisMs, 140);
    expect(CelestialMotion.reducedZAxisMs, 40);
    expect(CelestialMotion.reducedYAxisMs, 44);
    expect(CelestialMotion.scoreHoldMs, 220);
    expect(CelestialMotion.scoreFlightMs, 460);
    expect(CelestialMotion.ledOpenMs, 160);
    expect(CelestialMotion.rowEntryMs(reducedMotion: false), 240);
    expect(CelestialMotion.divinePulseMs, 1450);
    expect(CelestialMotion.celestialLightningMs, 1700);
    expect(CelestialMotion.divineSirenMs, 2200);
    expect(
      CelestialMotion.rowEntryMs(reducedMotion: false),
      isNot(CelestialMotion.divinePulseMs),
    );
  });

  test('practice and tournament controllers share cascade routing', () {
    final script = _script(const [4, 1, 1]);
    final practice = _run(script);
    final tournament = _run(script);
    addTearDown(practice.dispose);
    addTearDown(tournament.dispose);
    expect(practice.atmosphereCue!.kind, tournament.atmosphereCue!.kind);
    expect(practice.atmosphereCue!.action, tournament.atmosphereCue!.action);
    expect(practice.atmosphereCue!.combo, 6);
    expect(practice.atmosphereCue!.serial, 3);
    expect(practice.comboCue!.wave, 6);
  });

  test('atmosphere waits for the realized clear and ignores a repeat', () {
    final feedback = _controller();
    addTearDown(feedback.dispose);
    final script = _script(const [2, 4]);
    feedback.beginResolution(script, reducedMotion: false);
    expect(script.applied.cumulativeComboByWave, [2, 6]);
    expect(feedback.atmosphereCue, isNull);
    feedback.handleStep(
      AnimationStep.place(script.landing, script.placedPiece),
    );
    feedback.handleStep(const AnimationStep.shift(1, []));
    expect(feedback.atmosphereCue, isNull);
    feedback.handleStep(AnimationStep.clear(1, script.waves[0].cleared));
    expect(feedback.atmosphereCue, isNull);
    feedback.handleStep(AnimationStep.clear(2, script.waves[1].cleared));
    expect(feedback.atmosphereCue!.kind, CelestialAtmosphereKind.divineSiren);
    expect(feedback.atmosphereCue!.serial, 1);
    final serial = feedback.atmosphereCue!.serial;
    feedback.handleStep(AnimationStep.clear(2, script.waves[1].cleared));
    expect(feedback.atmosphereCue!.serial, serial);
    feedback.cancelActive();
    expect(feedback.atmosphereCue, isNull);
  });

  test('restart and reduced-motion disposal clear the effect', () {
    final feedback = _controller();
    final script = _script(const [4, 1, 1]);
    feedback.beginResolution(script, reducedMotion: true);
    expect(feedback.atmosphereCue!.reducedMotion, isTrue);
    expect(
      feedback.atmosphereCue!.durationMs,
      CelestialMotion.reducedAtmosphereMs,
    );
    expect(feedback.atmosphereCue!.serial, 3);
    feedback.beginResolution(script, reducedMotion: false);
    expect(feedback.atmosphereCue, isNull);
    feedback.dispose();
  });

  test('studio sequences escalate without a second event identity', () {
    final preview = AtmospherePreviewController(autoTimers: false);
    preview.playSequence(const [4, 5, 6], reducedMotion: false);
    expect(preview.cue!.kind, CelestialAtmosphereKind.divinePulse);
    preview.debugAdvance();
    expect(preview.cue!.kind, CelestialAtmosphereKind.celestialLightning);
    expect(preview.cue!.action, AtmosphereAction.takeover);
    preview.debugAdvance();
    expect(preview.cue!.kind, CelestialAtmosphereKind.divineSiren);
    expect(preview.cue!.action, AtmosphereAction.takeover);
    final siren = preview.cue!.durationMs;
    preview.playSequence(const [6, 7, 8], reducedMotion: false);
    expect(preview.cue!.action, AtmosphereAction.start);
    preview.debugAdvance();
    expect(preview.cue!.action, AtmosphereAction.reinforce);
    expect(preview.cue!.combo, 7);
    expect(preview.cue!.durationMs, greaterThan(siren));
    preview.debugAdvance();
    expect(preview.cue!.combo, 8);
    expect(
      preview.cue!.durationMs,
      lessThanOrEqualTo(CelestialMotion.sirenDurationCapMs),
    );
    preview.interrupt();
    expect(preview.cue, isNull);
    preview.dispose();
  });

  testWidgets('overlay ignores pointers, reduces motion, and disposes', (
    tester,
  ) async {
    final source = AtmospherePreviewController();
    addTearDown(source.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: CelestialComboAtmosphereOverlay(
          source: source,
          readCue: () => source.cue,
        ),
      ),
    );
    source.playCombo(4, reducedMotion: false);
    await tester.pump();
    final ignore = tester.widget<IgnorePointer>(
      find.byKey(const Key('celestial-combo-atmosphere')),
    );
    expect(ignore.ignoring, isTrue);
    expect(
      find.byKey(const Key('celestial-atmosphere-divinePulse')),
      findsOneWidget,
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: CelestialComboAtmosphereOverlay(
            source: source,
            readCue: () => source.cue,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('celestial-atmosphere-reduced')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('cue emitted during board build defers animation notification', (
    tester,
  ) async {
    final source = AtmospherePreviewController();
    addTearDown(source.dispose);
    var emit = false;
    Widget screen() => MaterialApp(
      home: Stack(
        children: [
          CelestialComboAtmosphereOverlay(
            source: source,
            readCue: () => source.cue,
          ),
          Builder(
            builder: (context) {
              if (emit) {
                emit = false;
                source.playCombo(6, reducedMotion: true);
              }
              return const SizedBox.expand();
            },
          ),
        ],
      ),
    );
    await tester.pumpWidget(screen());
    emit = true;
    await tester.pumpWidget(screen());
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const Key('celestial-atmosphere-reduced')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('studio stage triggers the three effects', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: Builder(
            builder: (context) => Scaffold(
              body: ListView(
                children: [
                  CelestialAtmosphereStudioPanel(
                    copy: TournamentCopy.of(context),
                    reducedMotion: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('celestial-atmosphere-tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('celestial-atmosphere-4')), findsOneWidget);
    expect(find.byKey(const Key('celestial-atmosphere-5')), findsOneWidget);
    expect(find.byKey(const Key('celestial-atmosphere-6')), findsOneWidget);
    expect(
      find.byKey(const Key('celestial-atmosphere-sequence')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('celestial-atmosphere-siren-chain')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('celestial-atmosphere-5')));
    await tester.pump();
    expect(find.textContaining('celestialLightning'), findsOneWidget);
    expect(
      find.byKey(const Key('celestial-atmosphere-reduced')),
      findsOneWidget,
    );
    final navigation = tester.getRect(
      find.byKey(GameplayAtmosphereScaffold.navigationKey),
    );
    final field = tester.getRect(
      find.byKey(GameplayAtmosphereScaffold.fieldKey),
    );
    expect(field.top, navigation.bottom);
    expect(field.top, greaterThan(navigation.top));
  });

  testWidgets('atmosphere field tracks the navigation bar on every height', (
    tester,
  ) async {
    Future<void> pump(double barHeight) {
      return tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(padding: EdgeInsets.only(top: 59)),
            child: Scaffold(
              body: SafeArea(
                child: GameplayAtmosphereScaffold(
                  navigationBar: SizedBox(height: barHeight),
                  atmosphere: const SizedBox.expand(),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
    }

    for (final barHeight in [48.0, 64.0]) {
      await pump(barHeight);
      final navigation = tester.getRect(
        find.byKey(GameplayAtmosphereScaffold.navigationKey),
      );
      final field = tester.getRect(
        find.byKey(GameplayAtmosphereScaffold.fieldKey),
      );
      final statusBar = MediaQuery.paddingOf(
        tester.element(find.byType(SafeArea)),
      ).top;
      expect(statusBar, 59);
      expect(navigation.top, greaterThanOrEqualTo(statusBar));
      expect(navigation.height, barHeight);
      expect(field.top, navigation.bottom);
      expect(field.overlaps(navigation), isFalse);
    }
  });
}

void _expectUnimodal(double Function(double t) sample) {
  final values = [for (var i = 0; i <= 20; i++) sample(i / 20)];
  var peak = 0;
  for (var i = 1; i < values.length; i++) {
    if (values[i] > values[peak] + 1e-9) peak = i;
  }
  for (var i = 1; i <= peak; i++) {
    expect(values[i] + 1e-9, greaterThanOrEqualTo(values[i - 1]));
  }
  for (var i = peak + 1; i < values.length; i++) {
    expect(values[i], lessThanOrEqualTo(values[i - 1] + 1e-9));
  }
}

double _deepest(List<Offset> points) {
  var maxY = 0.0;
  for (final point in points) {
    if (point.dy > maxY) maxY = point.dy;
  }
  return maxY;
}

bool _strictlyAlternating(List<Offset> points) {
  int? sign;
  for (var i = 1; i < points.length; i++) {
    final delta = points[i].dy - points[i - 1].dy;
    if (delta == 0) return false;
    final next = delta > 0 ? 1 : -1;
    if (sign != null && next != -sign) return false;
    sign = next;
  }
  return true;
}

Gameplay2PracticeFeedbackController _controller() {
  return Gameplay2PracticeFeedbackController(
    audio: RecordingGameplay2Audio(),
    haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
  );
}

Gameplay2PracticeFeedbackController _run(AnimationScript script) {
  final feedback = _controller();
  feedback.beginResolution(script, reducedMotion: false);
  for (final wave in script.waves) {
    feedback.handleStep(AnimationStep.clear(wave.wave, wave.cleared));
  }
  return feedback;
}

AnimationScript _script(List<int> groups) {
  final generated = generateChallenge(
    ChallengeGenerationConfig.profile(DifficultyProfile.easy),
    kUatChallengeSeed,
  ) as GeneratedChallenge;
  final state = generated.state;
  return AnimationScript(
    generation: 7,
    resolutionId: 9,
    preState: state,
    placedPiece: const Piece(shape: Shape.circle, direction: Direction.up),
    applied: MoveApplied(
      landing: Coordinate(row: 0, column: 0),
      turnsUsed: 1,
      scoreDelta: groups.length,
      waves: [
        for (var i = 0; i < groups.length; i++)
          WaveResult(
            wave: i + 1,
            cleared: [Coordinate(row: 0, column: 0)],
            scoreDelta: 1,
            moved: const [],
            matchGroupCount: groups[i],
          ),
      ],
      finalState: state,
    ),
  );
}
