part of '../../puzzle_duel_rules.dart';

/// Wombo v6 proof transport, not an authority for game score or XP.
/// At most 16 moves are encoded per request. The durable outbox must persist
/// the acknowledged cursor before continuing and fence it by account epoch.
const int kWomboProofChunkMoves = 16;
const int _womboProofMaxSafe = 9007199254740991;

final class WomboProofCursor {
  WomboProofCursor({
    required this.sequence,
    required this.turn,
    required this.digest,
  }) {
    if (sequence < 0 ||
        sequence > _womboProofMaxSafe ~/ kWomboProofChunkMoves + 1 ||
        turn < 0 ||
        turn > _womboProofMaxSafe ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest) ||
        turn > sequence * kWomboProofChunkMoves ||
        turn <
            (sequence == 0 ? 0 : (sequence - 1) * kWomboProofChunkMoves + 1)) {
      throw const FormatException('Invalid Wombo proof cursor');
    }
  }

  factory WomboProofCursor.start(int seed) {
    if (seed < 0 || seed > 0xffffffff) {
      throw const FormatException('Invalid Wombo proof seed');
    }
    return WomboProofCursor(
      sequence: 0,
      turn: 0,
      digest: sha256
          .convert(
            utf8.encode(
              'pzd.wombo.verify.v1:$kWomboRefillRulesetId:$kWomboRefillGeneratorId:$seed',
            ),
          )
          .toString(),
    );
  }

  final int sequence;
  final int turn;
  final String digest;

  Map<String, Object> toJson() => {
    'nextSequence': sequence,
    'nextTurn': turn,
    'headDigest': digest,
  };

  factory WomboProofCursor.parse(Map<Object?, Object?> json) {
    final sequence = json['nextSequence'];
    final turn = json['nextTurn'];
    final digest = json['headDigest'];
    if (sequence is! int || turn is! int || digest is! String) {
      throw const FormatException('Invalid Wombo proof cursor');
    }
    return WomboProofCursor(sequence: sequence, turn: turn, digest: digest);
  }
}

final class WomboProofChunk {
  WomboProofChunk._(this.body, this.next);
  final Map<String, Object?> body;
  final WomboProofCursor next;

  /// The caller provides the already-persisted natural terminal transcript.
  /// Generate only the next bounded chunk; do not replay earlier moves.
  factory WomboProofChunk.fromTerminal({
    required String completionId,
    required int seed,
    required List<Move> moves,
    required int score,
    required int bonusMoves,
    required WomboProofCursor cursor,
  }) {
    if (!RegExp(r'^[A-Za-z0-9._:-]{8,128}$').hasMatch(completionId) ||
        seed < 0 ||
        seed > 0xffffffff ||
        moves.isEmpty ||
        score < 0 ||
        score > _womboProofMaxSafe ||
        bonusMoves < 0 ||
        bonusMoves > _womboProofMaxSafe ||
        cursor.turn >= moves.length ||
        cursor.turn != cursor.sequence * kWomboProofChunkMoves ||
        (cursor.sequence == 0 &&
            cursor.digest != WomboProofCursor.start(seed).digest)) {
      throw const FormatException('Invalid Wombo terminal proof');
    }
    final end = (cursor.turn + kWomboProofChunkMoves)
        .clamp(0, moves.length)
        .toInt();
    final isFinal = end == moves.length;
    final bytes = <int>[];
    final wireMoves = <Map<String, Object?>>[];
    for (var i = cursor.turn; i < end; i++) {
      final move = moves[i];
      if (move.offerIndex < 0 ||
          move.offerIndex > 2 ||
          move.tap.row < 0 ||
          move.tap.row > 7 ||
          move.tap.column < 0 ||
          move.tap.column > 7) {
        throw const FormatException('Invalid Wombo proof move');
      }
      bytes.addAll([move.offerIndex, move.tap.row, move.tap.column]);
      wireMoves.add({
        'offerIndex': move.offerIndex,
        'tap': [move.tap.row, move.tap.column],
      });
    }
    final domain =
        'pzd.wombo.chunk.v1:${cursor.digest}:${cursor.sequence}:${cursor.turn}:${isFinal ? 1 : 0}:';
    final digest = sha256.convert([
      ...utf8.encode(domain),
      ...bytes,
    ]).toString();
    return WomboProofChunk._(
      Map.unmodifiable({
        'kind': 'wombo_chunk_v1',
        'completionId': completionId,
        'seed': seed,
        'rulesetId': kWomboRefillRulesetId,
        'rulesetVersion': kWomboRefillRulesetVersion,
        'generatorId': kWomboRefillGeneratorId,
        'profileId': WomboPlayableCandidate.finalProfile.id,
        'sequence': cursor.sequence,
        'startTurn': cursor.turn,
        'previousDigest': cursor.digest,
        'moves': wireMoves,
        'final': isFinal,
        if (isFinal) 'claimedScore': score,
        if (isFinal) 'claimedBonusMoves': bonusMoves,
      }),
      WomboProofCursor(
        sequence: cursor.sequence + 1,
        turn: end,
        digest: digest,
      ),
    );
  }
}
