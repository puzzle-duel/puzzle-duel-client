import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  test('XP is 20 percent of tournament XP with integer math', () {
    expect(womboComboXpAward(), 20);
    expect(womboComboXpAward(tournamentXp: 100), 20);
    expect((100 * 20) ~/ 100, 20);
  });

  test('same seed generates identical 8x8 boards', () {
    final first = generateWomboComboChallenge(42);
    final second = generateWomboComboChallenge(42);
    expect(first, isA<WomboComboGenerated>());
    expect(second, isA<WomboComboGenerated>());
    final a = (first as WomboComboGenerated).challenge;
    final b = (second as WomboComboGenerated).challenge;
    expect(a.state.boardSize, 8);
    expect(a.state.moveLimit, kWomboComboBaseMoveLimit);
    expect(a.state.rulesVersion, RulesVersion.core001V2);
    expect(a.state.toJson(), b.state.toJson());
    expect(a.play.celestial.queue, hasLength(4));
    expect(a.play.celestial.queue.first, hasLength(8));
    expect(a.state.boardSize, 8);
  });

  test('reward ledger grants each combo tier once and stays cumulative', () {
    final ledger = WomboComboRewardLedger();
    expect(ledger.grantForMoveCombo(3), isEmpty);
    final efsane = ledger.grantForMoveCombo(4);
    expect(efsane.single.extraMoves, 1);
    expect(ledger.grantForMoveCombo(4), isEmpty);
    final inanilmaz = ledger.grantForMoveCombo(5);
    expect(inanilmaz.single.extraMoves, 2);
    final durdurulamaz = ledger.grantForMoveCombo(6);
    expect(durdurulamaz.single.extraMoves, 3);
    expect(ledger.extraMovesGranted, 6);
    expect(ledger.grantForMoveCombo(9), isEmpty);
    expect(ledger.extraMovesGranted, 6);
  });

  test('jumping to Durdurulamaz grants every newly reached tier once', () {
    final ledger = WomboComboRewardLedger();
    final granted = ledger.grantForMoveCombo(6);
    expect(granted.map((reward) => reward.extraMoves), [1, 2, 3]);
    expect(ledger.extraMovesGranted, 6);
    expect(ledger.grantForMoveCombo(6), isEmpty);
  });

  test('seed 7 greedy play grants extra moves once per reached tier', () {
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

    final generated = generateWomboComboChallenge(7) as WomboComboGenerated;
    var play = generated.challenge.play;
    final moves = <Move>[];
    while (play.board.status != GameStatus.ended) {
      final move = bestLegal(play);
      expect(move, isNotNull);
      final applied = applyWomboComboMove(play: play, move: move!);
      expect(applied.result, isA<MoveApplied>());
      expect(applied.celestialMove, isNotNull);
      moves.add(move);
      play = applied.play;
    }
    expect(play.ledger.extraMovesGranted, greaterThan(0));
    expect(play.board.moveLimit, 18 + play.ledger.extraMovesGranted);
    final replay = replayWomboComboMoves(seed: 7, moves: moves);
    expect(replay.ok, isTrue);
    expect(
      replay.play!.ledger.extraMovesGranted,
      play.ledger.extraMovesGranted,
    );
    expect(replay.score, play.board.score);
  });

  test('replay rejects illegal moves and accepts an empty move list', () {
    final generated = generateWomboComboChallenge(7) as WomboComboGenerated;
    final empty = replayWomboComboMoves(seed: 7, moves: const []);
    expect(empty.ok, isTrue);
    expect(empty.score, 0);
    expect(empty.play!.board, generated.challenge.state);

    final illegal = replayWomboComboMoves(
      seed: 7,
      moves: [Move(offerIndex: 0, tap: Coordinate(row: 99, column: 99))],
    );
    expect(illegal.ok, isFalse);
  });
}
