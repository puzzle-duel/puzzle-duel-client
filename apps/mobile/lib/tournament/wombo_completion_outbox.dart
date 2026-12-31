import 'dart:async';
import 'dart:convert';

import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Current server award policy, not an authority to mint confirmed XP.
const int kWomboCompletionXp = 20;

enum WomboCompletionState { pending, confirmed, rejected }

/// Local deterministic proof. This is NOT a server receipt.
final class WomboCompletionProof {
  WomboCompletionProof._({
    required this.completionId,
    required this.seed,
    required this.profileId,
    required this.rulesetId,
    required this.rulesetVersion,
    required this.generatorId,
    required List<Move> moves,
    required this.score,
    required this.bonusMoves,
  }) : moves = List.unmodifiable(moves);

  static final _idPattern = RegExp(r'^[A-Za-z0-9_-]{8,128}$');

  final String completionId;
  final int seed;
  final String profileId;
  final String rulesetId;
  final int rulesetVersion;
  final String generatorId;
  final List<Move> moves;
  final int score;
  final int bonusMoves;

  /// Prove that the pinned engine accepts every move, reaches terminal state,
  /// and agrees with the claimed totals. Never trust just a local score.
  factory WomboCompletionProof.verify({
    required String completionId,
    required WomboPlayState play,
    required List<Move> moves,
  }) {
    final proof = WomboCompletionProof._(
      completionId: completionId,
      seed: play.seed,
      profileId: play.profile.id,
      rulesetId: play.board.config.rulesetId,
      rulesetVersion: play.board.config.rulesetVersion,
      generatorId: play.board.config.generatorId,
      moves: moves,
      score: play.board.score,
      bonusMoves: play.bonusMovesGranted,
    );
    if (play.board.status != GameStatus.ended || !proof._valid()) {
      throw StateError('Wombo completion is not locally verified');
    }
    return proof;
  }

  bool _valid() {
    if (!_idPattern.hasMatch(completionId) ||
        seed < 0 ||
        seed > 0xffffffff ||
        moves.isEmpty ||
        score < 0 ||
        bonusMoves < 0) {
      return false;
    }
    final extendedEpoch = rulesetId == kWomboExtendedRulesetId &&
        rulesetVersion == kWomboExtendedRulesetVersion &&
        generatorId == kWomboFinalGeneratorId;
    final finalEpoch = extendedEpoch ||
        (rulesetId == kWomboFinalRulesetId &&
            rulesetVersion == kWomboFinalRulesetVersion &&
            generatorId == kWomboFinalGeneratorId);
    final profile = finalEpoch
        ? (profileId == WomboPlayableCandidate.finalProfile.id
            ? WomboPlayableCandidate.finalProfile
            : null)
        : WomboPlayableCandidate.profileById(profileId);
    if (profile == null) return false;
    try {
      WomboPlayState replayed;
      if (rulesetId == kWomboRulesetId &&
          rulesetVersion == kWomboRulesetVersion &&
          generatorId == kWomboGeneratorId) {
        final replay = replayWomboMoves(seed, moves, profile: profile);
        if (!replay.ok) return false;
        replayed = replay.play;
      } else if ((rulesetId == kWomboHybridRulesetId &&
              rulesetVersion == kWomboHybridRulesetVersion &&
              generatorId == kWomboHybridGeneratorId) ||
          (rulesetId == kWomboSharedRulesetId &&
              rulesetVersion == kWomboSharedRulesetVersion &&
              generatorId == kWomboSharedGeneratorId) ||
          finalEpoch) {
        var state = finalEpoch
            ? startFinalPatternWomboCelestialPlay(seed, extendedBonus: extendedEpoch)
            : rulesetId == kWomboSharedRulesetId
            ? startSharedPatternWomboCelestialPlay(seed, profile: profile)
            : startWomboCelestialPlay(seed, profile: profile);
        for (final move in moves) {
          if (state.play.board.status == GameStatus.ended) return false;
          final applied = applyWomboCelestialMove(state, move);
          if (applied.result is! WomboPlayMoveApplied) return false;
          state = applied.state;
        }
        replayed = state.play;
      } else {
        return false;
      }
      return replayed.board.status == GameStatus.ended &&
          replayed.board.score == score &&
          replayed.bonusMovesGranted == bonusMoves;
    } catch (_) {
      return false;
    }
  }

  Map<String, Object?> toJson() => {
    'completionId': completionId,
    'seed': seed,
    'profileId': profileId,
    'rulesetId': rulesetId,
    'rulesetVersion': rulesetVersion,
    'generatorId': generatorId,
    'moves': [for (final move in moves) move.toJson()],
    'claimedScore': score,
    'claimedBonusMoves': bonusMoves,
  };

  /// Validate persisted proof again before accepting or sending it.
  static WomboCompletionProof parse(Object? raw) {
    if (raw is! Map || raw['moves'] is! List) {
      throw const FormatException('invalid Wombo proof');
    }
    final moves = <Move>[];
    for (final item in raw['moves'] as List) {
      if (item is! Map || item['tap'] is! List) {
        throw const FormatException('invalid Wombo move');
      }
      final tap = item['tap'] as List;
      if (tap.length != 2 || tap[0] is! int || tap[1] is! int) {
        throw const FormatException('invalid Wombo coordinate');
      }
      moves.add(Move(
        offerIndex: item['offerIndex'] as int,
        tap: Coordinate(row: tap[0] as int, column: tap[1] as int),
      ));
    }
    final proof = WomboCompletionProof._(
      completionId: raw['completionId'] as String,
      seed: raw['seed'] as int,
      profileId: raw['profileId'] as String,
      rulesetId: raw['rulesetId'] as String,
      rulesetVersion: raw['rulesetVersion'] as int,
      generatorId: raw['generatorId'] as String,
      moves: moves,
      score: raw['claimedScore'] as int,
      bonusMoves: raw['claimedBonusMoves'] as int,
    );
    if (!proof._valid()) throw const FormatException('Wombo proof mismatch');
    return proof;
  }
}

final class WomboCompletionRecord {
  const WomboCompletionRecord({
    required this.proof,
    required this.state,
    this.receipt,
    this.rejection,
  });

  final WomboCompletionProof proof;
  final WomboCompletionState state;
  final Map<String, Object?>? receipt;
  final String? rejection;

  Map<String, Object?> toJson(String scope) => {
    'schema': 1,
    'scope': scope,
    'proof': proof.toJson(),
    'state': state.name,
    'receipt': receipt,
    'rejection': rejection,
  };
}

bool _validWomboReceipt(Object? raw, WomboCompletionProof proof) {
  if (raw is! Map ||
      raw['granted'] != true ||
      raw['sourceType'] != 'wombo_completion' ||
      raw['sourceId'] != proof.completionId ||
      raw['ruleVersion'] != ProgressionRule.version ||
      raw['xpDelta'] != kWomboCompletionXp) {
    return false;
  }
  final total = raw['awardedTotalXP'];
  final revision = raw['revision'];
  if (total is! int ||
      total < kWomboCompletionXp ||
      total > (1 << 53) ||
      revision is! int ||
      revision < 1) {
    return false;
  }
  final previous = ProgressionMath.levelForXp(total - kWomboCompletionXp);
  final next = ProgressionMath.snapshotForXp(total);
  return raw['previousLevel'] == previous &&
      raw['awardedLevel'] == next.level &&
      raw['levelsGained'] == next.level - previous &&
      raw['frameTier'] == next.frameTier.wire;
}

final class WomboReplayReply {
  const WomboReplayReply(this.status, this.body);
  final int status;
  final Map<String, Object?> body;
}

typedef WomboReplayPost = Future<WomboReplayReply> Function(
  Map<String, Object?> body,
);

/// Durable, account-scoped outbox. Store proof before any network request.
/// Retry keeps the same completion id. Do not treat a missing award as success.
final class WomboCompletionOutbox {
  WomboCompletionOutbox(this._kv);
  final LocalKvStore _kv;
  static final _locks = <String, Future<void>>{};

  String _prefix(PracticeIdentityScope scope) =>
      'wombo-completion.${scope.storageKey}.';
  String _file(PracticeIdentityScope scope, String id) =>
      '${_prefix(scope)}$id.json';

  Future<T> _locked<T>(String key, Future<T> Function() work) async {
    final previous = _locks[key] ?? Future<void>.value();
    final gate = Completer<void>();
    _locks[key] = gate.future;
    try {
      await previous;
      return await work();
    } finally {
      gate.complete();
      if (identical(_locks[key], gate.future)) _locks.remove(key);
    }
  }

  Future<WomboCompletionRecord?> _read(
    PracticeIdentityScope scope,
    String file,
  ) async {
    if (!await _kv.exists(file)) return null;
    final source = await _kv.read(file);
    if (source == null) throw const FormatException('unreadable Wombo proof');
    final raw = jsonDecode(source);
    if (raw is! Map ||
        raw['schema'] != 1 ||
        raw['scope'] != scope.storageKey) {
      throw const FormatException('invalid Wombo record scope');
    }
    final proof = WomboCompletionProof.parse(raw['proof']);
    if (file != _file(scope, proof.completionId)) {
      throw const FormatException('Wombo record identity mismatch');
    }
    final state = WomboCompletionState.values.byName(raw['state'] as String);
    final receipt = raw['receipt'];
    if (state == WomboCompletionState.confirmed &&
        !_validWomboReceipt(receipt, proof)) {
      throw const FormatException('invalid Wombo receipt');
    }
    return WomboCompletionRecord(
      proof: proof,
      state: state,
      receipt: receipt is Map ? Map<String, Object?>.from(receipt) : null,
      rejection: raw['rejection'] as String?,
    );
  }

  Future<void> _save(PracticeIdentityScope scope, WomboCompletionRecord record) =>
      _kv.writeAtomic(
        _file(scope, record.proof.completionId),
        jsonEncode(record.toJson(scope.storageKey)),
      );

  Future<void> record({
    required PracticeIdentityScope scope,
    required WomboCompletionProof proof,
  }) => _locked(_file(scope, proof.completionId), () async {
    final existing = await _read(scope, _file(scope, proof.completionId));
    if (existing != null) {
      if (jsonEncode(existing.proof.toJson()) != jsonEncode(proof.toJson())) {
        throw StateError('Wombo completion id conflict');
      }
      return;
    }
    await _save(scope, WomboCompletionRecord(
      proof: proof,
      state: WomboCompletionState.pending,
    ));
  });

  Future<List<WomboCompletionRecord>> records(PracticeIdentityScope scope) async {
    final names = await _kv.listFileNames();
    final result = <WomboCompletionRecord>[];
    for (final name in names) {
      if (!name.startsWith(_prefix(scope)) || !name.endsWith('.json')) continue;
      final record = await _read(scope, name);
      if (record != null) result.add(record);
    }
    return List.unmodifiable(result);
  }

  /// Pending XP is a local private projection only; never server-confirmed.
  Future<int> pendingXp(PracticeIdentityScope scope) async =>
      (await records(scope))
          .where((record) => record.state == WomboCompletionState.pending)
          .length * kWomboCompletionXp;

  /// Call on network recovery, startup, resume, or a fresh completion.
  /// Caller supplies account/epoch fence and authenticated transport.
  Future<void> sync({
    required PracticeIdentityScope scope,
    required bool Function() stillCurrent,
    required WomboReplayPost post,
    required void Function(Map<String, Object?> receipt) onConfirmed,
    void Function(String completionId)? onRejected,
  }) async {
    if (scope.kind != PracticeIdentityKind.player || !stillCurrent()) return;
    for (final record in await records(scope)) {
      if (!stillCurrent()) return;
      if (record.state != WomboCompletionState.pending) continue;
      final file = _file(scope, record.proof.completionId);
      await _locked(file, () async {
        if (!stillCurrent()) return;
        final fresh = await _read(scope, file);
        if (fresh == null || fresh.state != WomboCompletionState.pending) return;
        WomboReplayReply reply;
        try {
          reply = await post(fresh.proof.toJson());
        } catch (_) {
          return; // Durable pending record survives offline/transient failure.
        }
        if (!stillCurrent()) return;
        final body = reply.body;
        final receipt = body['progressionAward'];
        if ((reply.status == 200 || reply.status == 201) &&
            body['verified'] == true &&
            body['xpGranted'] == true &&
            body['score'] == fresh.proof.score &&
            body['bonusMoves'] == fresh.proof.bonusMoves &&
            body['xpDelta'] == kWomboCompletionXp &&
            receipt is Map &&
            _validWomboReceipt(receipt, fresh.proof)) {
          final confirmed = Map<String, Object?>.from(receipt);
          await _save(scope, WomboCompletionRecord(
            proof: fresh.proof,
            state: WomboCompletionState.confirmed,
            receipt: confirmed,
          ));
          if (stillCurrent()) onConfirmed(confirmed);
          return;
        }
        // A missing progression receipt, unavailable v2 deployment or retryable
        // response cannot discard the proof or pretend to have granted XP.
        if (reply.status == 409 &&
            const {
              'WOMBO_REPLAY_REJECTED',
              'WOMBO_GAME_INCOMPLETE',
              'WOMBO_SCORE_MISMATCH',
              'IDEMPOTENCY_PAYLOAD_CONFLICT',
            }.contains(body['error'])) {
          await _save(scope, WomboCompletionRecord(
            proof: fresh.proof,
            state: WomboCompletionState.rejected,
            rejection: body['error'] as String,
          ));
          if (stillCurrent()) onRejected?.call(fresh.proof.completionId);
        }
      });
    }
  }
}
