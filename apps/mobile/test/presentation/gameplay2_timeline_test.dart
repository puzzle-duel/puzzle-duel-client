import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  test('timeline is derived from engine waves and does not invent combos', () {
    final state = V4GameState(
      boardSize: 5,
      baseMoveLimit: 25,
      bonusCap: 8,
      bonusGranted: 0,
      blocked: const [],
      cells: [
        [null, null, null, null, null],
        [
          null,
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
          null,
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
          null,
        ],
        [null, null, null, null, null],
        [null, null, null, null, null],
        [null, null, null, null, null],
      ],
      offers: [
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.left),
        ),
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.diamond, direction: V4Direction.up),
        ),
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.triangle, direction: V4Direction.up),
        ),
      ],
      futurePieces: const [],
      turnsUsed: 0,
      score: 0,
      status: V4GameStatus.inProgress,
    );
    final applied = applyMoveV4(
      state,
      V4Move(offerIndex: 0, row: 1, col: 2),
    ) as V4MoveApplied;
    final timeline = buildGameplay2Timeline(
      generation: 1,
      resolutionId: 9,
      applied: applied,
      offerIndex: 0,
    );
    expect(timeline.frames, isNotEmpty);
    expect(timeline.events.first.kind, Gameplay2EventKind.placementAccepted);
    expect(
      timeline.events.any((e) => e.kind == Gameplay2EventKind.clearImpact),
      isTrue,
    );
    // Single wave → no combo announce.
    expect(
      timeline.events.any((e) => e.kind == Gameplay2EventKind.comboAnnounce),
      isFalse,
    );
    final plan = sfxPlanFor(timeline);
    expect(plan, contains(Gameplay2SfxId.clearWave1));
    expect(plan, isNot(contains(Gameplay2SfxId.clear)));
    expect(plan.where((id) => id.isDarkTitanVoice), isEmpty);
    expect(comboCopyTr(2), 'BRAVO!');
    expect(comboCopyEn(3), 'AMAZING!');
  });
}
