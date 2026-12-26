import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_explosion_layer.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tiers increase together and cap waves at six', () {
    final fonts = [
      for (final wave in [2, 3, 4, 5]) ComboEscalationProfile.of(wave).fontSize,
    ];
    expect(fonts, [30, 38, 46, 56]);
    for (var i = 1; i < fonts.length; i++) {
      expect(fonts[i], greaterThan(fonts[i - 1]));
    }
    expect(ComboEscalationProfile.of(9).fontSize, 64);
    expect(ComboEscalationProfile.of(9).shockwaves, 4);
    expect(ComboEscalationProfile.of(9).particleBudget, 80);
    expect(
      [for (final tier in ComboEscalationProfile.tiers) tier.particleBudget],
      [8, 14, 24, 36, 56, 80],
    );
    expect(
      [for (final tier in ComboEscalationProfile.tiers) tier.shockwaves],
      [0, 1, 1, 2, 3, 4],
    );
    expect(
      [for (final tier in ComboEscalationProfile.tiers) tier.shakeDp],
      [0, 0, 1, 3, 5, 7],
    );
    expect(ComboEscalationProfile.of(2).core, const Color(0xFF5EEAD4));
    expect(ComboEscalationProfile.of(2).glow, const Color(0xFF16C7AE));
    expect(ComboEscalationProfile.of(3).core, const Color(0xFFC4B5FD));
    expect(ComboEscalationProfile.of(4).core, const Color(0xFFFCD77B));
    expect(ComboEscalationProfile.of(5).core, const Color(0xFFFFF2D0));
    expect(ComboEscalationProfile.of(5).glow, const Color(0xFFCF9AFF));
    expect(comboCopyTr(2), 'BRAVO!');
    expect(comboCopyTr(5), 'İNANILMAZ!');
    expect(comboCopyTr(6), 'DURDURULAMAZ!');
    expect(comboCopyEn(3), 'AMAZING!');
    expect(comboCopyEn(6), 'UNSTOPPABLE!');
    expect(comboSupportingCopy(5), '5× COMBO');
    expect(comboSupportingCopy(6), '6× COMBO');
  });

  test('measured headlines keep approved sizes when they fit', () {
    const wide = 1400.0;
    for (final turkish in [true, false]) {
      final fonts = [
        for (final wave in [2, 3, 4, 5])
          comboHeadlineFontSize(
            boardWidth: wide,
            wave: wave,
            text: turkish ? comboCopyTr(wave) : comboCopyEn(wave),
          ),
      ];
      expect(fonts, [30, 38, 46, 56]);
    }
    const tight = 280.0;
    for (final turkish in [true, false]) {
      for (final wave in [2, 3, 4, 5, 8]) {
        final text = turkish ? comboCopyTr(wave) : comboCopyEn(wave);
        expect(
          comboMeasuredPeakWidth(boardWidth: tight, wave: wave, text: text),
          lessThanOrEqualTo(tight - 16),
        );
      }
    }
    final bravo = comboHeadlineFontSize(
      boardWidth: 420,
      wave: 2,
      text: comboCopyEn(2),
    );
    final unstoppable = comboHeadlineFontSize(
      boardWidth: 420,
      wave: 8,
      text: comboCopyEn(8),
    );
    expect(bravo, 30);
    expect(unstoppable, lessThan(56));
    final scaled = comboHeadlineFontSize(
      boardWidth: wide,
      wave: 5,
      text: comboCopyEn(5),
      textScale: 2,
    );
    expect(scaled, lessThan(56));
    expect(
      comboHeadlineFontSize(
        boardWidth: wide,
        wave: 2,
        text: comboCopyEn(2),
        textScale: 2,
      ),
      30,
    );
  });

  test('W6 headline fits narrow boards after glyph-width quantization', () {
    for (final width in [240.0, 264.0, 280.0, 320.0, 390.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final text in [comboCopyTr(6), comboCopyEn(6)]) {
          final font = comboHeadlineFontSize(
            boardWidth: width,
            wave: 6,
            text: text,
            textScale: scale,
          );
          expect(font, greaterThan(0));
          expect(
            comboMeasuredPeakWidth(
              boardWidth: width,
              wave: 6,
              text: text,
              textScale: scale,
            ),
            lessThanOrEqualTo(width - 16),
          );
        }
      }
    }
  });

  test('motion keyframes and retarget keep one headline', () {
    final enter = sampleComboMotion(
      progress: 0,
      overshoot: 1.36,
      reducedMotion: false,
    );
    expect(enter.scale, closeTo(0.45, 0.001));
    expect(enter.opacity, 0);
    expect(enter.dy, closeTo(16, 0.001));
    final overshoot = sampleComboMotion(
      progress: 0.14,
      overshoot: 1.36,
      reducedMotion: false,
    );
    expect(overshoot.scale, closeTo(1.36, 0.001));
    expect(overshoot.opacity, 1);
    final exit = sampleComboMotion(
      progress: 1,
      overshoot: 1.36,
      reducedMotion: false,
    );
    expect(exit.scale, closeTo(1.06, 0.001));
    expect(exit.opacity, 0);
    expect(exit.dy, closeTo(-20, 0.001));
    final reduced = sampleComboMotion(
      progress: 0.5,
      overshoot: 1.36,
      reducedMotion: true,
    );
    expect(reduced.scale, 1);
    expect(reduced.dy, 0);
    expect(reduced.opacity, 1);
    final held = sampleComboMotion(
      progress: 0.5,
      overshoot: 1.12,
      reducedMotion: false,
    );
    expect(held.scale, closeTo(1, 0.001));
    expect(held.opacity, 1);
    expect(held.dy, 0);
    final origin = comboRetargetOrigin(
      fromWave: 2,
      toWave: 3,
      progress: 0.5,
      reducedMotion: false,
    )!;
    final carried = sampleRetargetedComboMotion(
      progress: 0,
      overshoot: 1.20,
      reducedMotion: false,
      origin: origin,
    );
    expect(carried.scale, closeTo(origin.scale, 0.001));
    expect(carried.opacity, closeTo(origin.opacity, 0.001));
    expect(carried.dy, closeTo(origin.dy, 0.001));
    expect(carried.scale, isNot(closeTo(1.20, 0.001)));
    final blended = sampleRetargetedComboMotion(
      progress: 0.14,
      overshoot: 1.20,
      reducedMotion: false,
      origin: origin,
    );
    expect(blended.opacity, greaterThan(0.9));
    expect(blended.scale, lessThan(1.20));
    final finished = sampleRetargetedComboMotion(
      progress: 1,
      overshoot: 1.20,
      reducedMotion: false,
      origin: origin,
    );
    expect(finished.scale, closeTo(exit.scale, 0.001));
    expect(finished.opacity, closeTo(exit.opacity, 0.001));
    expect(finished.dy, closeTo(exit.dy, 0.001));
    expect(
      comboRetargetOrigin(
        fromWave: 5,
        toWave: 5,
        progress: 0.5,
        reducedMotion: false,
      ),
      isNull,
    );
    expect(
      comboRetargetOrigin(
        fromWave: 5,
        toWave: 4,
        progress: 0.5,
        reducedMotion: false,
      ),
      isNull,
    );
  });

  test('haptic envelopes stay inside native limits', () {
    expect(gameplay2WavePattern(2).pulses, gameplay2FormerInanilmazPulses);
    for (final wave in [1, 2, 3, 4, 5, 9]) {
      final pattern = gameplay2WavePattern(wave);
      expect(gameplay2HapticPatternValid(pattern), isTrue, reason: pattern.id);
      expect(pattern.durationMs, lessThanOrEqualTo(750));
    }
    expect(gameplay2WavePattern(3).durationMs, inInclusiveRange(320, 380));
    expect(gameplay2WavePattern(4).durationMs, inInclusiveRange(450, 500));
    expect(gameplay2WavePattern(5).durationMs, 680);
    expect(gameplay2WavePattern(6).durationMs, 750);
    expect(gameplay2WavePattern(6).priority, greaterThan(gameplay2WavePattern(5).priority));
    expect(gameplay2WavePattern(6).pulses.length, greaterThan(gameplay2WavePattern(5).pulses.length));
    for (final wave in [3, 4, 5, 6]) {
      final kinds = gameplay2WavePattern(wave).events
          .map((event) => event.kind);
      expect(kinds, contains(Gameplay2HapticEventKind.transient));
      expect(kinds, contains(Gameplay2HapticEventKind.continuous));
    }
    final scaled = scaleGameplay2Haptic(gameplay2WavePattern(5), 0.5);
    expect(scaled.peakIntensity, lessThanOrEqualTo(0.5));
    expect(scaled.pulses.first.sharpness, 1);
    final payload = gameplay2HapticChannelPayload(gameplay2WavePattern(4));
    final events = payload['events']! as List<Map<String, Object?>>;
    expect(events.any((event) => event['kind'] == 'continuous'), isTrue);
    expect(events.any((event) => event['kind'] == 'transient'), isTrue);
    expect(
      gameplay2HapticPatternValid(
        const Gameplay2HapticPattern(
          'w5',
          [],
          events: [
            Gameplay2HapticEvent.continuous(0, 800, [
              Gameplay2HapticEnvelopePoint(0, 1.2, 0.2),
              Gameplay2HapticEnvelopePoint(800, 0, 0),
            ]),
          ],
        ),
      ),
      isFalse,
    );
  });

  test(
    'priority keeps W5 playing through bonus and cancels on a new resolution',
    () {
      final transport = RecordingHapticTransport();
      final director = Gameplay2HapticDirector(transport: transport);
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.clearImpact,
          atMs: 0,
          wave: 2,
        ),
      );
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.clearImpact,
          atMs: 40,
          wave: 5,
        ),
      );
      expect(director.patterns.map((pattern) => pattern.id), ['w2', 'w5']);
      expect(transport.cancels, 1);
      final cancels = transport.cancels;
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.bonusGrant,
          atMs: 80,
          bonusGranted: 3,
        ),
      );
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.comboAnnounce,
          atMs: 90,
          wave: 5,
        ),
      );
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.placementAccepted,
          atMs: 100,
        ),
      );
      expect(transport.cancels, cancels);
      expect(director.patterns.last.id, 'w5');
      director.cancel();
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.placementAccepted,
          atMs: 0,
        ),
      );
      expect(director.patterns.last.id, 'place');
    },
  );

  test('preference, disposal and a late unsupported callback stay quiet', () {
    final transport = RecordingHapticTransport()..deferUnsupported = true;
    final director = Gameplay2HapticDirector(transport: transport);
    director.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: 0,
        wave: 5,
      ),
    );
    director.cancel();
    transport.releaseDeferred();
    expect(director.fallbacks, isEmpty);

    final live = RecordingHapticTransport();
    final enabled = Gameplay2HapticDirector(transport: live);
    enabled.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: 0,
        wave: 4,
      ),
    );
    final before = live.cancels;
    enabled.setGlobalEnabled(false);
    expect(live.cancels, before + 1);
    enabled.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: 10,
        wave: 5,
      ),
    );
    expect(enabled.patterns, hasLength(1));

    enabled.dispose();
    final played = enabled.patterns.length;
    enabled.setGlobalEnabled(true);
    enabled.handle(
      const Gameplay2Event(kind: Gameplay2EventKind.placementAccepted, atMs: 0),
    );
    expect(enabled.patterns, hasLength(played));

    final reduced = Gameplay2HapticDirector();
    final full = Gameplay2HapticDirector();
    final applied = applyGameplay2UatDemoMove(Gameplay2UatScenarioId.cascade5)!;
    for (final event in buildGameplay2Timeline(
      generation: 1,
      resolutionId: 1,
      applied: applied,
      offerIndex: 0,
      reducedMotion: true,
    ).events) {
      reduced.handle(event);
    }
    for (final event in buildGameplay2Timeline(
      generation: 1,
      resolutionId: 1,
      applied: applied,
      offerIndex: 0,
      reducedMotion: false,
    ).events) {
      full.handle(event);
    }
    expect(
      reduced.patterns.map((pattern) => pattern.id),
      full.patterns.map((pattern) => pattern.id),
    );
  });

  test('particle budget is per wave and shake does not own hit testing', () {
    final particles = buildGameplay2BurstParticles(
      centers: const [Offset(10, 10), Offset(30, 30)],
      colors: const [Color(0xFF2EE6A6), Color(0xFF9B6BFF)],
      budget: ComboEscalationProfile.of(5).particleBudget,
      wave: 5,
    );
    expect(particles, hasLength(56));
    expect(
      buildGameplay2BurstParticles(
        centers: const [Offset.zero],
        colors: const [Color(0xFFFFFFFF)],
        budget: 0,
        wave: 1,
      ),
      isEmpty,
    );
  });

  test('studio preview does not change the cascade 5 oracle', () {
    final session = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
      backgroundGeneration: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade5);
    final oracle = applyGameplay2UatDemoMove(Gameplay2UatScenarioId.cascade5)!;
    expect(session.celestialImpact, isTrue);
    final before = stateHashV4(session.state!);
    session.previewEscalation(5, sound: false);
    expect(session.comboCue?.wave, 5);
    expect(session.explosionFlash?.wave, 5);
    expect(stateHashV4(session.state!), before);
    session.setCelestialImpact(false);
    expect(session.celestialImpact, isFalse);
    session.onAppBackground();
    expect(session.comboCue, isNull);
    expect(session.explosionFlash, isNull);
    expect(session.restartAndPlayDemo(reducedMotion: true), isTrue);
    expect(session.metrics.turnsUsed, 1);
    expect(session.metrics.lastWaveCount, 5);
    expect(session.metrics.score, 5100);
    expect(session.metrics.lastBonusThisMove, 3);
    expect(stateHashV4(session.state!), stateHashV4(oracle.finalState));
  });

  testWidgets('typography retargets, keeps bonus, and honors reduced motion', (
    tester,
  ) async {
    Future<void> show({
      required int wave,
      required int generation,
      int bonus = 0,
      bool reduced = false,
      bool turkish = false,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Gameplay2ComboOverlay(
              wave: wave,
              bonusPoints: bonus,
              localeTurkish: turkish,
              boardWidth: 300,
              generation: generation,
              resolutionId: 1,
              reducedMotion: reduced,
            ),
          ),
        ),
      );
    }

    await show(wave: 2, generation: 1);
    expect(find.text('BRAVO!'), findsOneWidget);
    expect(find.text('2× COMBO'), findsOneWidget);
    expect(find.text('HARİKA!'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    final mid = tester.widget<Opacity>(
      find.byKey(const Key('gameplay2-combo-motion')),
    );
    expect(mid.opacity, greaterThan(0.9));

    await show(wave: 3, generation: 1);
    expect(find.text('BRAVO!'), findsNothing);
    expect(find.text('AMAZING!'), findsOneWidget);
    expect(find.text('3× COMBO'), findsOneWidget);
    expect(
      tester
          .widget<Opacity>(find.byKey(const Key('gameplay2-combo-motion')))
          .opacity,
      greaterThan(0.9),
    );

    await show(wave: 3, generation: 1, bonus: 3);
    expect(find.text('AMAZING!'), findsOneWidget);
    expect(find.text('+3 bonus moves'), findsOneWidget);
    expect(
      tester
          .widget<Opacity>(find.byKey(const Key('gameplay2-combo-motion')))
          .opacity,
      greaterThan(0.9),
    );

    await show(wave: 5, generation: 2, turkish: true);
    expect(find.text('İNANILMAZ!'), findsOneWidget);
    expect(find.text('5× COMBO'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await show(wave: 4, generation: 3, reduced: true);
    await tester.pump(const Duration(milliseconds: 140));
    final scale = tester.widget<Transform>(
      find.byKey(const Key('gameplay2-combo-scale')),
    );
    expect(scale.transform.getMaxScaleOnAxis(), closeTo(1, 0.001));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1800));
    expect(tester.takeException(), isNull);
  });

  testWidgets('visual shake reuses its ticker across successive combos', (
    tester,
  ) async {
    Future<void> show(double shakeDp, String token) => tester.pumpWidget(
      MaterialApp(
        home: Gameplay2VisualShake(
          shakeDp: shakeDp,
          token: token,
          child: const SizedBox(key: Key('board-grid'), width: 40, height: 40),
        ),
      ),
    );
    final transform = find.descendant(
      of: find.byType(Gameplay2VisualShake),
      matching: find.byType(Transform),
    );
    for (final token in ['first', 'second', 'third']) {
      await show(5, token);
      await tester.pump(const Duration(milliseconds: 35));
      expect(transform, findsOneWidget);
      expect(tester.widget<Transform>(transform).transformHitTests, isFalse);
      expect(tester.takeException(), isNull);
      await show(0, token);
      expect(transform, findsNothing);
      expect(find.byKey(const Key('board-grid')), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('visual shake leaves hit testing on the child', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Gameplay2VisualShake(
          shakeDp: 5,
          token: 'wave-5',
          child: SizedBox(key: Key('board-grid'), width: 40, height: 40),
        ),
      ),
    );
    final transform = tester.widget<Transform>(
      find.descendant(
        of: find.byType(Gameplay2VisualShake),
        matching: find.byType(Transform),
      ),
    );
    expect(transform.transformHitTests, isFalse);
    expect(find.byKey(const Key('board-grid')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets(
    'retarget keeps the visible sample and reduced motion stays safe',
    (tester) async {
      Future<void> show({
        required int wave,
        bool reduced = false,
        bool celestial = true,
        double textScale = 1,
      }) {
        return tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: MaterialApp(
              home: Center(
                child: Gameplay2ComboOverlay(
                  wave: wave,
                  bonusPoints: 0,
                  localeTurkish: false,
                  celestial: celestial,
                  reducedMotion: reduced,
                  boardWidth: 1400,
                  generation: 1,
                  resolutionId: 1,
                ),
              ),
            ),
          ),
        );
      }

      await show(wave: 2);
      await tester.pump(const Duration(milliseconds: 400));
      final before = tester.widget<Transform>(
        find.byKey(const Key('gameplay2-combo-scale')),
      );
      final beforeScale = before.transform.getMaxScaleOnAxis();
      final beforeOpacity = tester
          .widget<Opacity>(find.byKey(const Key('gameplay2-combo-motion')))
          .opacity;
      expect(beforeOpacity, greaterThan(0.9));

      await show(wave: 3);
      final carried = tester.widget<Transform>(
        find.byKey(const Key('gameplay2-combo-scale')),
      );
      expect(carried.transform.getMaxScaleOnAxis(), closeTo(beforeScale, 0.02));
      expect(
        tester
            .widget<Opacity>(find.byKey(const Key('gameplay2-combo-motion')))
            .opacity,
        closeTo(beforeOpacity, 0.02),
      );

      await show(wave: 3, reduced: true);
      expect(
        tester
            .widget<Opacity>(find.byKey(const Key('gameplay2-combo-motion')))
            .opacity,
        greaterThan(0.9),
      );
      expect(tester.takeException(), isNull);

      await show(wave: 4, celestial: false);
      expect(find.text('LEGENDARY!'), findsOneWidget);
      await show(wave: 4, celestial: true);
      expect(find.text('LEGENDARY!'), findsOneWidget);
      await show(wave: 4, celestial: false);
      await show(wave: 4, celestial: true);
      expect(find.text('LEGENDARY!'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final headline = tester.widget<Text>(find.text('LEGENDARY!'));
      expect(
        headline.style!.fontSize,
        comboHeadlineFontSize(boardWidth: 1400, wave: 4, text: 'LEGENDARY!'),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1800));
      expect(tester.takeException(), isNull);
    },
  );

  test('repeated and lower previews restart without touching the oracle', () {
    final session = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
      backgroundGeneration: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade5);
    final before = stateHashV4(session.state!);
    session.previewEscalation(5, sound: false);
    final first = session.comboCue!;
    expect(first.wave, 5);
    expect(first.previewIdentity, isNot(0));
    session.previewEscalation(5, sound: false);
    final second = session.comboCue!;
    expect(second.wave, 5);
    expect(second.previewIdentity, isNot(first.previewIdentity));
    session.previewEscalation(2, sound: false);
    expect(session.comboCue?.wave, 2);
    expect(session.comboCue?.previewIdentity, isNot(second.previewIdentity));
    expect(stateHashV4(session.state!), before);
  });

  testWidgets(
    'a sequence shares identity and a finished preview clears itself',
    (tester) async {
      final session = Gameplay2StudioSession(
        audio: RecordingGameplay2Audio(),
        haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
        backgroundGeneration: false,
      );
      addTearDown(session.dispose);
      session.previewEscalationSequence(sound: false);
      expect(session.comboCue, isNull);
      await tester.pump(const Duration(milliseconds: 430));
      expect(session.comboCue?.wave, 2);
      final identity = session.comboCue!.previewIdentity;
      await tester.pump(const Duration(milliseconds: 430));
      expect(session.comboCue?.wave, 3);
      expect(session.comboCue?.previewIdentity, identity);

      session.previewEscalation(2, sound: false);
      expect(session.comboCue?.wave, 2);
      await tester.pump(const Duration(milliseconds: 749));
      expect(session.comboCue, isNotNull);
      await tester.pump(const Duration(milliseconds: 2));
      expect(session.comboCue, isNull);
      expect(session.explosionFlash, isNull);
    },
  );

  test('an active resolution keeps its presentation and taps honor motion', () {
    final playing = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
      backgroundGeneration: false,
    );
    playing.setScenario(Gameplay2UatScenarioId.cascade2);
    expect(playing.applySuggestedTap(), isTrue);
    expect(playing.inputLocked, isTrue);
    playing.previewEscalation(5, sound: false);
    expect(playing.comboCue, isNull);
    expect(playing.explosionFlash, isNull);
    playing.dispose();

    final tap = suggestedTapFor(Gameplay2UatScenarioId.cascade2)!;
    final full = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
      backgroundGeneration: false,
    );
    full.setScenario(Gameplay2UatScenarioId.cascade2);
    full.selectOffer(0);
    full.tapCell(tap.row, tap.col);
    expect(full.inputLocked, isTrue);
    full.dispose();

    final reduced = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
      backgroundGeneration: false,
    );
    addTearDown(reduced.dispose);
    reduced.setScenario(Gameplay2UatScenarioId.cascade2);
    reduced.selectOffer(0);
    reduced.tapCell(tap.row, tap.col, reducedMotion: true);
    expect(reduced.inputLocked, isFalse);
    expect(reduced.metrics.lastWaveCount, 2);
    expect(reduced.metrics.score, 900);
    expect(stateHashV4(reduced.state!), isNotEmpty);
  });

  test(
    'W5 priority expires without cutting the tail, and stale cues stay quiet',
    () {
      final transport = RecordingHapticTransport();
      var clock = DateTime.utc(2026);
      final director = Gameplay2HapticDirector(
        transport: transport,
        now: () => clock,
      );
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.clearImpact,
          atMs: 0,
          wave: 5,
        ),
      );
      expect(gameplay2WavePattern(5).durationMs, 680);
      final duringTail = transport.cancels;
      clock = clock.add(const Duration(milliseconds: 679));
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.placementAccepted,
          atMs: 0,
        ),
      );
      expect(transport.cancels, duringTail);
      expect(director.patterns.last.id, 'w5');
      clock = clock.add(const Duration(milliseconds: 1));
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.placementAccepted,
          atMs: 0,
        ),
      );
      expect(transport.cancels, duringTail);
      expect(director.patterns.last.id, 'place');

      void stale(void Function(Gameplay2HapticDirector director) drop) {
        final deferred = RecordingHapticTransport()..deferUnsupported = true;
        final waiting = Gameplay2HapticDirector(transport: deferred);
        waiting.handle(
          const Gameplay2Event(
            kind: Gameplay2EventKind.clearImpact,
            atMs: 0,
            wave: 5,
          ),
        );
        drop(waiting);
        deferred.releaseDeferred();
        expect(waiting.fallbacks, isEmpty);
      }

      stale((director) => director.applyStyle(Gameplay2HapticStyle.legacy));
      stale((director) => director.setGlobalEnabled(false));
      stale((director) => director.cancel());
      stale((director) => director.dispose());
    },
  );
}
