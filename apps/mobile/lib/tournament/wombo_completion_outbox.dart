import 'dart:async';
import 'dart:convert';

import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/progression/domain/wombo_xp.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Historical proof epochs only. v6 uses score-based verified XP.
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
    this.bestWave,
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
  final int? bestWave;

  bool get refillEpoch => rulesetId == kWomboRefillRulesetId &&
      rulesetVersion == kWomboRefillRulesetVersion &&
      generatorId == kWomboRefillGeneratorId;
  int get estimatedXp => refillEpoch ? womboXpForScore(score) : kWomboCompletionXp;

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
      bestWave: play.board.config.rulesetId == kWomboRefillRulesetId ? play.bestWaveCount : null,
    );
    if (play.board.status != GameStatus.ended ||
        (proof.refillEpoch && play.board.turnsUsed != moves.length) || !proof._valid()) {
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
    // v6 gameplay already used the pinned local engine for every tap. A
    // persisted transcript is an untrusted claim, not replayed on reads;
    // the CPU-bounded server worker alone verifies it and grants XP.
    if (refillEpoch) {
      return profileId == WomboPlayableCandidate.finalProfile.id &&
          score <= 9007199254740991 && bonusMoves <= 9007199254740991 &&
          bestWave != null && bestWave! >= 0 &&
          bestWave! <= 9007199254740991 &&
          moves.every((move) => move.offerIndex >= 0 && move.offerIndex <= 2 &&
              move.tap.row >= 0 && move.tap.row < 8 &&
              move.tap.column >= 0 && move.tap.column < 8);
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
    if (refillEpoch) 'bestWave': bestWave,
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
      bestWave: raw['bestWave'] as int?,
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
  if (proof.refillEpoch) {
    if (raw is! Map || raw['verified'] != true ||
        raw['completionId'] != proof.completionId ||
        raw['score'] != proof.score || raw['bonusMoves'] != proof.bonusMoves ||
        raw['bestWave'] != proof.bestWave ||
        raw['xpDelta'] != proof.estimatedXp ||
        raw['xpGranted'] != (proof.estimatedXp > 0)) {
      return false;
    }
    final profile = raw['confirmedProfile'];
    if (profile is! Map) return false;
    final total = profile['totalXP'];
    final revision = profile['revision'];
    if (total is! int || total < proof.estimatedXp || total > 9007199254740991 ||
        revision is! int || revision < 0 || revision > 9007199254740991 ||
        (revision == 0 && total != 0)) {
      return false;
    }
    final snapshot = ProgressionMath.snapshotForXp(total);
    if (profile['level'] != snapshot.level ||
        profile['frameTier'] != snapshot.frameTier.wire) {
      return false;
    }
    final award = raw['progressionAward'];
    if (proof.estimatedXp == 0) return award == null;
    return award is Map && award['granted'] == true &&
        award['sourceType'] == 'wombo_completion' &&
        award['sourceId'] == proof.completionId &&
        award['ruleVersion'] == ProgressionRule.version &&
        award['xpDelta'] == proof.estimatedXp &&
        award['awardedTotalXP'] == total && award['revision'] == revision &&
        revision > 0 &&
        award['previousLevel'] == ProgressionMath.levelForXp(total - proof.estimatedXp) &&
        award['awardedLevel'] == snapshot.level &&
        award['levelsGained'] == snapshot.level - ProgressionMath.levelForXp(total - proof.estimatedXp) &&
        award['frameTier'] == snapshot.frameTier.wire;
  }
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

/// Immutable validated terminal receipt, including an optional zero-XP
/// completion which has no progression ledger award.
final class WomboConfirmation {
  const WomboConfirmation({
    required this.completionId,
    required this.xpDelta,
    required this.totalXP,
    required this.revision,
    required this.ruleVersion,
    required this.levelsGained,
  });
  final String completionId;
  final int xpDelta;
  final int totalXP;
  final int revision;
  final String ruleVersion;
  final int levelsGained;

  factory WomboConfirmation.fromValidatedReceipt(Map<String, Object?> receipt) {
    if (receipt['verified'] == true) {
      final profile = receipt['confirmedProfile'] as Map;
      final award = receipt['progressionAward'] as Map?;
      return WomboConfirmation(
        completionId: receipt['completionId'] as String,
        xpDelta: receipt['xpDelta'] as int,
        totalXP: profile['totalXP'] as int,
        revision: profile['revision'] as int,
        ruleVersion: ProgressionRule.version,
        levelsGained: (award?['levelsGained'] as int?) ?? 0,
      );
    }
    return WomboConfirmation(
      completionId: receipt['sourceId'] as String,
      xpDelta: receipt['xpDelta'] as int,
      totalXP: receipt['awardedTotalXP'] as int,
      revision: receipt['revision'] as int,
      ruleVersion: receipt['ruleVersion'] as String,
      levelsGained: receipt['levelsGained'] as int,
    );
  }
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

  // Cursor lives in a separate small atomic file. Never rewrite a long
  // immutable transcript just to acknowledge another 16 moves.
  String _cursorFile(PracticeIdentityScope scope, String id) => 
      '${_prefix(scope)}$id.cursor';

  Future<WomboProofCursor> _readCursor(PracticeIdentityScope scope, WomboCompletionProof proof) async {
    final file = _cursorFile(scope, proof.completionId);
    if (!await _kv.exists(file)) return WomboProofCursor.start(proof.seed);
    final raw = jsonDecode((await _kv.read(file)) ?? 'null');
    if (raw is! Map || raw['scope'] != scope.storageKey ||
        raw['completionId'] != proof.completionId || raw['seed'] != proof.seed) {
      throw const FormatException('Invalid Wombo upload cursor owner');
    }
    final cursor = WomboProofCursor.parse(raw);
    if (cursor.turn > proof.moves.length ||
        (cursor.turn < proof.moves.length && cursor.turn != cursor.sequence * kWomboProofChunkMoves) ||
        (cursor.sequence == 0 && cursor.digest != WomboProofCursor.start(proof.seed).digest)) {
      throw const FormatException('Invalid Wombo upload cursor');
    }
    return cursor;
  }

  Future<void> _saveCursor(PracticeIdentityScope scope, WomboCompletionProof proof, WomboProofCursor cursor) =>
      _kv.writeAtomic(_cursorFile(scope, proof.completionId), jsonEncode({
        'scope': scope.storageKey,
        'completionId': proof.completionId,
        'seed': proof.seed,
        ...cursor.toJson(),
      }));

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
      (await records(scope)).where((record) => record.state == WomboCompletionState.pending)
          .fold<int>(0, (total, record) => total + record.proof.estimatedXp);

  /// Pending is a state, not an XP sum. A naturally ended zero-XP game also
  /// requires a server terminal receipt.
  Future<bool> hasPending(PracticeIdentityScope scope) async =>
      (await records(scope)).any((record) => record.state == WomboCompletionState.pending);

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
    // At most 16 network requests per flight, shared across all games.
    // The controller backs off pending jobs and resumes on lifecycle events.
    var budget = 16;
    Future<WomboReplayReply> boundedPost(Map<String, Object?> body) async {
      if (budget <= 0 || !stillCurrent()) throw StateError('Wombo sync yielded');
      budget--;
      return post(body);
    }
    for (final record in await records(scope)) {
      if (budget <= 0) return;
      if (!stillCurrent()) return;
      if (record.state != WomboCompletionState.pending) continue;
      final file = _file(scope, record.proof.completionId);
      await _locked(file, () async {
        if (!stillCurrent()) return;
        final fresh = await _read(scope, file);
        if (fresh == null || fresh.state != WomboCompletionState.pending) return;
        if (fresh.proof.refillEpoch) {
          await _syncRefill(scope: scope, proof: fresh.proof,
            stillCurrent: stillCurrent, post: boundedPost,
            onConfirmed: onConfirmed, onRejected: onRejected);
          return;
        }
        WomboReplayReply reply;
        try {
          reply = await boundedPost(fresh.proof.toJson());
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
        if ((reply.status == 400 && body['error'] == 'WOMBO_REQUEST_INVALID') ||
            (reply.status == 409 &&
            const {
              'WOMBO_REPLAY_REJECTED',
              'WOMBO_GAME_INCOMPLETE',
              'WOMBO_SCORE_MISMATCH',
              'IDEMPOTENCY_PAYLOAD_CONFLICT',
            }.contains(body['error']))) {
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

  Future<void> _syncRefill({
    required PracticeIdentityScope scope,
    required WomboCompletionProof proof,
    required bool Function() stillCurrent,
    required WomboReplayPost post,
    required void Function(Map<String, Object?> receipt) onConfirmed,
    void Function(String completionId)? onRejected,
  }) async {
    var cursor = await _readCursor(scope, proof);
    Future<WomboReplayReply> readStatus() => post({
      'kind': 'wombo_status_v1', 'completionId': proof.completionId,
    });
    Future<void> reject(String reason) async {
      if (!stillCurrent()) return;
      await _save(scope, WomboCompletionRecord(
        proof: proof, state: WomboCompletionState.rejected, rejection: reason,
      ));
      if (stillCurrent()) onRejected?.call(proof.completionId);
    }
    // This is not a busy poll: upload only bounded immutable chunks, then at
    // most one status read per scheduled flight. Offline leaves the cursor.
    try {
      while (stillCurrent() && cursor.turn < proof.moves.length) {
        final chunk = WomboProofChunk.fromTerminal(
          completionId: proof.completionId, seed: proof.seed,
          moves: proof.moves, score: proof.score, bonusMoves: proof.bonusMoves,
          cursor: cursor,
        );
        final reply = await post(chunk.body);
        if (!stillCurrent()) return;
        if (reply.status == 409) {
          // A partial upload may have expired. Reset only if the owner-scoped
          // status says it is absent; never replace a conflicting proof.
          final status = await readStatus();
          if (!stillCurrent()) return;
          if (status.status == 404 && cursor.sequence > 0) {
            await _saveCursor(scope, proof, WomboProofCursor.start(proof.seed));
          } else if (status.status == 200 && status.body['state'] == 'rejected') {
            await reject('WOMBO_REPLAY_REJECTED');
          } else if (status.status == 200 || status.status == 404) {
            await reject('IDEMPOTENCY_PAYLOAD_CONFLICT');
          }
          return;
        }
        if (reply.status != 200 && reply.status != 202) return;
        final remote = WomboProofCursor.parse(reply.body);
        if (remote.sequence < chunk.next.sequence || remote.turn < chunk.next.turn ||
            remote.turn > proof.moves.length ||
            (remote.sequence == chunk.next.sequence &&
                (remote.turn != chunk.next.turn || remote.digest != chunk.next.digest))) {
          return;
        }
        // Duplicate ACK may report an ahead server cursor. The server matched
        // this exact immutable chunk; advance only one local chunk, not to an
        // unknown remote digest. Subsequent duplicate ACKs reconcile safely.
        cursor = chunk.next;
        await _saveCursor(scope, proof, cursor);
        if (!stillCurrent()) return;
        if (reply.body['state'] == 'rejected' || reply.body['state'] == 'quarantined') {
          await reject(reply.body['state'] == 'rejected'
              ? 'WOMBO_REPLAY_REJECTED' : 'WOMBO_VERIFICATION_QUARANTINED');
          return;
        }
      }
      if (!stillCurrent() || cursor.turn != proof.moves.length) return;
      final reply = await readStatus();
      if (!stillCurrent()) return;
      // A sealed upload should never expire. An absent server record leaves
      // the local result pending for recovery, not optimistically confirmed.
      if (reply.status != 200) return;
      final remote = WomboProofCursor.parse(reply.body);
      if (remote.sequence != cursor.sequence || remote.turn != cursor.turn ||
          remote.digest != cursor.digest) {
        return;
      }
      final state = reply.body['state'];
      if (state == 'rejected' || state == 'quarantined') {
        await reject(state == 'rejected' ? 'WOMBO_REPLAY_REJECTED' : 'WOMBO_VERIFICATION_QUARANTINED');
      } else if (state == 'verified' && _validWomboReceipt(reply.body['receipt'], proof)) {
        final receipt = Map<String, Object?>.from(reply.body['receipt'] as Map);
        await _save(scope, WomboCompletionRecord(
          proof: proof, state: WomboCompletionState.confirmed, receipt: receipt,
        ));
        if (stillCurrent()) onConfirmed(receipt);
      }
    } catch (_) {
      // Durable proof and last acknowledged cursor survive transient errors,
      // termination, or account change. No XP is minted locally.
    }
  }

}
