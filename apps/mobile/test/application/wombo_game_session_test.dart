import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test('Wombo session starts an 8x8 board with 18 moves', () {
    final session = GameSession();
    expect(session.startWomboRound(seed: 42), isTrue);
    expect(session.view.isWomboCombo, isTrue);
    expect(session.view.canonicalState!.boardSize, 8);
    expect(session.view.canonicalState!.moveLimit, 18);
    expect(session.view.movesRemaining, 18);
    expect(session.view.womboExtraMoves, 0);
    expect(session.view.celestialQueue, isNotNull);
    expect(session.view.celestialQueue, hasLength(4));
    expect(session.view.celestialQueue!.first, hasLength(8));
    session.dispose();
  });

  test('Practice start clears a previous Wombo session', () {
    final session = GameSession();
    session.startWomboRound(seed: 42);
    session.startRound(profile: DifficultyProfile.easy, seed: 7);
    expect(session.view.isWomboCombo, isFalse);
    expect(session.view.canonicalState!.boardSize, 5);
    session.dispose();
  });

  test('seed 7 Wombo session grants extra moves into remaining budget', () {
    Move? bestLegal(WomboComboPlayState play) {
      Move? best;
      var bestCombo = -1;
      final state = play.board;
      for (var offer = 0; offer < 3; offer++) {
        final piece = state.offers[offer].pieceOrNull;
        if (piece == null) continue;
        for (var row = 0; row < state.boardSize; row++) {
          for (var col = 0; col < state.boardSize; col++) {
            final tap = Coordinate(row: row, column: col);
            if (!canPlaceAt(
              boardSize: state.boardSize,
              cells: state.cells,
              blocked: state.blocked,
              piece: piece,
              tap: tap,
            )) {
              continue;
            }
            final move = Move(offerIndex: offer, tap: tap);
            final applied = applyWomboComboMove(play: play, move: move);
            if (applied.result is MoveApplied &&
                (applied.result as MoveApplied).comboCount > bestCombo) {
              best = move;
              bestCombo = (applied.result as MoveApplied).comboCount;
            }
          }
        }
      }
      return best;
    }

    final session = GameSession();
    expect(session.startWomboRound(seed: 7), isTrue);
    while (session.view.canonicalState!.status != GameStatus.ended) {
      final move = bestLegal(session.womboPlay!);
      expect(move, isNotNull);
      session.selectOffer(move!.offerIndex);
      expect(session.submitTap(move.tap), isTrue);
      session.completeResolution(
        generation: session.view.generation,
        resolutionId: session.view.activeResolutionId,
      );
    }
    expect(session.view.womboExtraMoves, greaterThan(0));
    expect(
      session.view.canonicalState!.moveLimit,
      18 + session.view.womboExtraMoves,
    );
    expect(session.womboMoves, isNotEmpty);
    session.dispose();
  });
}
