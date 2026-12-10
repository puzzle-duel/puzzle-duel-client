import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

AnimationScript _practiceScript() {
  final generated =
      generateChallenge(
            ChallengeGenerationConfig.profile(DifficultyProfile.easy),
            kUatChallengeSeed,
          )
          as GeneratedChallenge;
  for (var offer = 0; offer < 3; offer++) {
    if (!generated.state.offers[offer].isSelectable) continue;
    for (var r = 0; r < generated.state.boardSize; r++) {
      for (var c = 0; c < generated.state.boardSize; c++) {
        final tap = Coordinate(row: r, column: c);
        if (generated.state.blocked.contains(tap)) continue;
        if (generated.state.cells[r][c] != null) continue;
        final result = applyMove(
          generated.state,
          Move(offerIndex: offer, tap: tap),
        );
        if (result is MoveApplied) {
          return AnimationScript(
            generation: 1,
            resolutionId: 9,
            preState: generated.state,
            applied: result,
            placedPiece: generated.state.offers[offer].pieceOrNull!,
          );
        }
      }
    }
  }
  throw StateError('no MoveApplied for practice haptic fixture');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  late bool channelSupported;
  late bool playReturnsPlayed;
  var clock = DateTime.utc(2026, 12, 10);

  setUp(() {
    calls = <MethodCall>[];
    channelSupported = true;
    playReturnsPlayed = true;
    clock = DateTime.utc(2026, 12, 10);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(NativeGameplay2HapticTransport.channelName),
          (call) async {
            calls.add(call);
            switch (call.method) {
              case 'prepare':
                return {'supported': channelSupported};
              case 'play':
                return {
                  'supported': channelSupported,
                  'played': playReturnsPlayed,
                };
              case 'cancel':
              case 'dispose':
                return null;
              default:
                fail('unexpected haptic method ${call.method}');
            }
          },
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(NativeGameplay2HapticTransport.channelName),
          null,
        );
  });

  Gameplay2PracticeFeedbackController production({
    bool hapticsEnabled = true,
  }) {
    return Gameplay2PracticeFeedbackController.forProductionPractice(
      hapticsEnabled: hapticsEnabled,
      audio: RecordingGameplay2Audio(),
      hapticChannel: const MethodChannel(
        NativeGameplay2HapticTransport.channelName,
      ),
      now: () => clock,
    );
  }

  List<MethodCall> plays() =>
      calls.where((c) => c.method == 'play').toList(growable: false);

  List<MethodCall> cancels() =>
      calls.where((c) => c.method == 'cancel').toList(growable: false);

  test('production Practice composition prepares native haptics channel', () async {
    final feedback = production();
    await Future<void>.delayed(Duration.zero);
    expect(
      calls.where((c) => c.method == 'prepare'),
      isNotEmpty,
      reason: 'pzd/gameplay2_haptics prepare must run',
    );
    expect(feedback.haptics.transport, isA<NativeGameplay2HapticTransport>());
    expect(feedback.haptics.intensity, 1.0);
    feedback.dispose();
  });

  test('accepted placement and W1–W5 invoke native play with approved payloads', () async {
    final feedback = production();
    await Future<void>.delayed(Duration.zero);
    final script = _practiceScript();
    feedback.beginResolution(
      script,
      reducedMotion: false,
      waveCountOverride: 5,
    );
    feedback.handleStep(
      AnimationStep.place(script.landing, script.placedPiece),
    );
    for (var wave = 1; wave <= 5; wave++) {
      // Advance past prior priority window so each wave can play.
      clock = clock.add(const Duration(milliseconds: 800));
      feedback.handleStep(
        AnimationStep.clear(wave, [Coordinate(row: 0, column: 0)]),
        clearCells: [(row: 0, col: 0, shape: Shape.circle)],
      );
    }
    await Future<void>.delayed(Duration.zero);

    final playCalls = plays();
    expect(playCalls, hasLength(6), reason: 'place + W1..W5');

    Map<String, Object?> args(int index) =>
        Map<String, Object?>.from(playCalls[index].arguments as Map);

    expect(args(0)['pulses'], isA<List<dynamic>>());
    expect((args(0)['pulses'] as List).single['intensity'], closeTo(0.22, 1e-9));

    expect((args(1)['pulses'] as List).single['intensity'], closeTo(0.48, 1e-9));

    final w2 = args(2)['pulses'] as List;
    expect(w2, hasLength(5));
    expect(w2.last['intensity'], closeTo(1.0, 1e-9));

    final w3Events = args(3)['events'] as List;
    expect(w3Events, isNotEmpty);
    expect(
      gameplay2WavePattern(3).durationMs,
      inInclusiveRange(320, 380),
    );

    final w4Events = args(4)['events'] as List;
    expect(w4Events, isNotEmpty);
    expect(
      gameplay2WavePattern(4).durationMs,
      inInclusiveRange(450, 500),
    );

    final w5Events = args(5)['events'] as List;
    expect(w5Events, isNotEmpty);
    expect(
      gameplay2WavePattern(5).durationMs,
      inInclusiveRange(650, 750),
    );

    feedback.dispose();
  });

  test('global haptics off blocks native play; re-enable restores it', () async {
    final feedback = production(hapticsEnabled: true);
    await Future<void>.delayed(Duration.zero);
    final before = plays().length;
    feedback.setHapticsEnabled(false);
    feedback.handleStep(
      AnimationStep.clear(1, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    await Future<void>.delayed(Duration.zero);
    expect(plays(), hasLength(before));

    feedback.setHapticsEnabled(true);
    feedback.handleStep(
      AnimationStep.clear(2, [Coordinate(row: 1, column: 1)]),
      clearCells: [(row: 1, col: 1, shape: Shape.diamond)],
    );
    await Future<void>.delayed(Duration.zero);
    expect(plays(), hasLength(before + 1));
    feedback.dispose();
  });

  test('restart and dispose cancel stale native patterns', () async {
    final feedback = production();
    await Future<void>.delayed(Duration.zero);
    final script = _practiceScript();
    feedback.beginResolution(script, reducedMotion: false);
    feedback.handleStep(
      AnimationStep.clear(4, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    await Future<void>.delayed(Duration.zero);
    final cancelsBeforeRestart = cancels().length;
    feedback.cancelActive();
    await Future<void>.delayed(Duration.zero);
    expect(cancels().length, greaterThan(cancelsBeforeRestart));

    final cancelsBeforeDispose = cancels().length;
    feedback.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(cancels().length, greaterThan(cancelsBeforeDispose));
    expect(calls.where((c) => c.method == 'dispose'), isNotEmpty);
  });

  test('native unsupported responses use the existing fallback path', () async {
    channelSupported = false;
    final feedback = production();
    await Future<void>.delayed(Duration.zero);
    feedback.handleStep(
      AnimationStep.clear(3, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    await Future<void>.delayed(Duration.zero);
    expect(feedback.haptics.fallbacks, contains('w3'));
    // Unsupported short-circuits before invoke play when supported=false
    // after prepare; prepare already recorded the capability.
    expect(calls.where((c) => c.method == 'prepare'), isNotEmpty);
    feedback.dispose();
  });

  test('W5 celestial tail is not cancelled by a lower-priority cue', () async {
    final feedback = production();
    await Future<void>.delayed(Duration.zero);
    feedback.beginResolution(
      _practiceScript(),
      reducedMotion: false,
      waveCountOverride: 5,
    );
    feedback.handleStep(
      AnimationStep.clear(5, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    await Future<void>.delayed(Duration.zero);
    final playsAfterW5 = plays().length;
    final cancelsAfterW5 = cancels().length;

    // Still inside the 680 ms W5 window.
    clock = clock.add(const Duration(milliseconds: 200));
    feedback.handleStep(
      AnimationStep.place(
        Coordinate(row: 0, column: 1),
        const Piece(shape: Shape.circle, direction: Direction.up),
      ),
    );
    feedback.handleStep(
      AnimationStep.clear(1, [Coordinate(row: 0, column: 2)]),
      clearCells: [(row: 0, col: 2, shape: Shape.triangle)],
    );
    await Future<void>.delayed(Duration.zero);

    expect(plays(), hasLength(playsAfterW5));
    expect(cancels(), hasLength(cancelsAfterW5));

    // After the W5 window expires, a lower cue may start without cancel().
    clock = clock.add(const Duration(milliseconds: 500));
    feedback.handleStep(
      AnimationStep.clear(2, [Coordinate(row: 1, column: 1)]),
      clearCells: [(row: 1, col: 1, shape: Shape.diamond)],
    );
    await Future<void>.delayed(Duration.zero);
    expect(plays().length, greaterThan(playsAfterW5));
    expect(cancels(), hasLength(cancelsAfterW5));
    feedback.dispose();
  });
}
