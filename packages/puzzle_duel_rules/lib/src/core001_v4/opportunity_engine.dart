/// Combo Opportunity Engine — offline/pre-start manifest quality selection.
///
/// Spec §8: up to 16 candidates, beam depth 5 / width 12, 10k node budget,
/// canonical hash dedupe, stable integer-tuple ranking, ordinal tie-break.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'canonical.dart';
import 'generator_v2.dart';
import 'resolution.dart';
import 'types.dart';

const int kCoeMaxCandidates = 16;
const int kCoeBeamDepth = 5;
const int kCoeBeamWidth = 12;
const int kCoeNodeBudget = 10000;

final class CoeCandidateMetrics {
  const CoeCandidateMetrics({
    required this.ordinal,
    required this.fullyProbed,
    required this.firstMoveScoringOptions,
    required this.firstMoveTwoPlusOptions,
    required this.earlyTwoPlusDepth,
    required this.distinctTwoPlusRoots,
    required this.maxWaveInProbe,
    required this.totalScoreInProbe,
    required this.legalOptionSamples,
  });

  final int ordinal;
  final bool fullyProbed;
  final int firstMoveScoringOptions;
  final int firstMoveTwoPlusOptions;
  final int earlyTwoPlusDepth; // min depth of 2+ wave, or 99 if none
  final int distinctTwoPlusRoots;
  final int maxWaveInProbe;
  final int totalScoreInProbe;
  final int legalOptionSamples;

  /// Higher is better. Lexicographic integer tuple (negated where lower-is-better).
  List<int> get rankKey => [
        fullyProbed ? 1 : 0,
        firstMoveScoringOptions > 0 ? 1 : 0,
        firstMoveTwoPlusOptions > 0 ? 1 : 0,
        earlyTwoPlusDepth == 99 ? 0 : (100 - earlyTwoPlusDepth),
        distinctTwoPlusRoots,
        firstMoveTwoPlusOptions,
        firstMoveScoringOptions,
        maxWaveInProbe,
        totalScoreInProbe,
        legalOptionSamples,
        -ordinal, // smaller ordinal wins ties
      ];
}

final class CoeSelection {
  const CoeSelection({
    required this.state,
    required this.specialIndices,
    required this.ordinal,
    required this.metrics,
    required this.candidateCount,
  });

  final V4GameState state;
  final List<int> specialIndices;
  final int ordinal;
  final CoeCandidateMetrics metrics;
  final int candidateCount;
}

int candidateDomainSeed(int seed, int ordinal) {
  final digest = sha256.convert(
    utf8.encode('PZD|gen-001.v2|candidate|$seed|$ordinal'),
  );
  return ByteData.sublistView(
    Uint8List.fromList(digest.bytes),
  ).getUint32(0, Endian.big);
}

/// Public COE entry (alias). Prefer this for ranked/practice v2 generation.
GenV2Result generateChallengeV2({
  required V4Difficulty profile,
  required int seed,
  int maxAttempts = 256,
  int maxCandidates = kCoeMaxCandidates,
  int nodeBudget = kCoeNodeBudget,
}) =>
    generateChallengeV2WithOpportunity(
      profile: profile,
      seed: seed,
      maxAttempts: maxAttempts,
      maxCandidates: maxCandidates,
      nodeBudget: nodeBudget,
    );

/// Generate via COE: evaluate up to 16 deterministic candidates and pick best.
GenV2Result generateChallengeV2WithOpportunity({
  required V4Difficulty profile,
  required int seed,
  int maxAttempts = 256,
  int maxCandidates = kCoeMaxCandidates,
  int nodeBudget = kCoeNodeBudget,
}) {
  final selected = selectOpportunityManifest(
    profile: profile,
    seed: seed,
    maxAttempts: maxAttempts,
    maxCandidates: maxCandidates,
    nodeBudget: nodeBudget,
  );
  if (selected == null) {
    return const GenV2Result.fail('generation_exhausted');
  }
  return GenV2Result.ok(selected.state, selected.specialIndices);
}

CoeSelection? selectOpportunityManifest({
  required V4Difficulty profile,
  required int seed,
  int maxAttempts = 256,
  int maxCandidates = kCoeMaxCandidates,
  int nodeBudget = kCoeNodeBudget,
}) {
  CoeSelection? best;
  var generated = 0;
  final candidateLimit = maxCandidates < 1 ? 1 : maxCandidates;
  for (var ordinal = 0; ordinal < candidateLimit; ordinal++) {
    final candidateSeed = candidateDomainSeed(seed, ordinal);
    final raw = generateChallengeV2Raw(
      profile: profile,
      seed: candidateSeed,
      maxAttempts: maxAttempts,
    );
    if (!raw.ok || raw.state == null || raw.specialIndices == null) continue;
    generated++;
    final metrics = probeCandidate(
      raw.state!,
      ordinal: ordinal,
      nodeBudget: nodeBudget,
    );
    final selection = CoeSelection(
      state: raw.state!,
      specialIndices: raw.specialIndices!,
      ordinal: ordinal,
      metrics: metrics,
      candidateCount: generated,
    );
    if (best == null || _compareRank(selection.metrics, best.metrics) > 0) {
      best = selection;
    }
  }
  // Fallback: if COE candidates fail, try base seed once (still S0 gated).
  if (best == null) {
    final raw = generateChallengeV2Raw(
      profile: profile,
      seed: seed,
      maxAttempts: maxAttempts,
    );
    if (!raw.ok || raw.state == null || raw.specialIndices == null) return null;
    final metrics = probeCandidate(raw.state!, ordinal: 0, nodeBudget: nodeBudget);
    return CoeSelection(
      state: raw.state!,
      specialIndices: raw.specialIndices!,
      ordinal: 0,
      metrics: metrics,
      candidateCount: 1,
    );
  }
  return best;
}

int _compareRank(CoeCandidateMetrics a, CoeCandidateMetrics b) {
  final ka = a.rankKey;
  final kb = b.rankKey;
  for (var i = 0; i < ka.length; i++) {
    final d = ka[i].compareTo(kb[i]);
    if (d != 0) return d;
  }
  return 0;
}

CoeCandidateMetrics probeCandidate(
  V4GameState initial, {
  required int ordinal,
  int nodeBudget = kCoeNodeBudget,
}) {
  var remaining = nodeBudget;
  var firstMoveScoring = 0;
  var firstMoveTwoPlus = 0;
  var earlyTwoPlusDepth = 99;
  final twoPlusRoots = <String>{};
  var maxWave = 0;
  var totalScore = 0;
  var legalSamples = 0;
  var fullyProbed = true;

  // Depth-0 legal enumeration for first-move signals.
  final rootMoves = _legalMoves(initial);
  legalSamples += rootMoves.length;
  for (final move in rootMoves) {
    if (remaining <= 0) {
      fullyProbed = false;
      break;
    }
    remaining--;
    final result = applyMoveV4(initial, move);
    if (result is! V4MoveApplied) continue;
    if (result.finalState.score > initial.score) firstMoveScoring++;
    if (result.waves.length >= 2) {
      firstMoveTwoPlus++;
      earlyTwoPlusDepth = 1;
      twoPlusRoots.add('${move.offerIndex}:${move.row}:${move.col}');
    }
    if (result.waves.length > maxWave) maxWave = result.waves.length;
    totalScore += result.finalState.score - initial.score;
  }

  // Beam search for deeper opportunity signals.
  var beam = <({V4GameState state, int depth})>[(state: initial, depth: 0)];
  final seen = <String>{stateHashV4(initial)};
  for (var depth = 0; depth < kCoeBeamDepth; depth++) {
    final next = <({V4GameState state, int depth, int score, int waves})>[];
    for (final node in beam) {
      final moves = _legalMoves(node.state);
      legalSamples += moves.length;
      for (final move in moves) {
        if (remaining <= 0) {
          fullyProbed = false;
          break;
        }
        remaining--;
        final result = applyMoveV4(node.state, move);
        if (result is! V4MoveApplied) continue;
        final hash = stateHashV4(result.finalState);
        if (!seen.add(hash)) continue;
        final wave = result.waves.length;
        if (wave > maxWave) maxWave = wave;
        totalScore += result.finalState.score - node.state.score;
        if (wave >= 2) {
          final d = node.depth + 1;
          if (d < earlyTwoPlusDepth) earlyTwoPlusDepth = d;
          if (node.depth == 0) {
            twoPlusRoots.add('${move.offerIndex}:${move.row}:${move.col}');
          }
        }
        next.add((
          state: result.finalState,
          depth: node.depth + 1,
          score: result.finalState.score,
          waves: wave,
        ));
      }
      if (remaining <= 0) {
        fullyProbed = false;
        break;
      }
    }
    next.sort((a, b) {
      final byWave = b.waves.compareTo(a.waves);
      if (byWave != 0) return byWave;
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return stateHashV4(a.state).compareTo(stateHashV4(b.state));
    });
    beam = [
      for (final n in next.take(kCoeBeamWidth)) (state: n.state, depth: n.depth),
    ];
    if (beam.isEmpty || remaining <= 0) break;
  }

  return CoeCandidateMetrics(
    ordinal: ordinal,
    fullyProbed: fullyProbed,
    firstMoveScoringOptions: firstMoveScoring,
    firstMoveTwoPlusOptions: firstMoveTwoPlus,
    earlyTwoPlusDepth: earlyTwoPlusDepth,
    distinctTwoPlusRoots: twoPlusRoots.length,
    maxWaveInProbe: maxWave,
    totalScoreInProbe: totalScore,
    legalOptionSamples: legalSamples,
  );
}

List<V4Move> _legalMoves(V4GameState state) {
  final moves = <V4Move>[];
  if (state.status != V4GameStatus.inProgress) return moves;
  final obstacles = blockedKeySet(state.blocked);
  for (var offer = 0; offer < 3; offer++) {
    if (!state.offers[offer].isSelectable) continue;
    for (var row = 0; row < state.boardSize; row++) {
      for (var col = 0; col < state.boardSize; col++) {
        if (obstacles.contains('$row,$col')) continue;
        if (state.cells[row][col] != null) continue;
        final result = applyMoveV4(
          state,
          V4Move(offerIndex: offer, row: row, col: col),
        );
        if (result is V4MoveApplied) {
          moves.add(V4Move(offerIndex: offer, row: row, col: col));
        }
      }
    }
  }
  return moves;
}
