/// Combo Opportunity Engine — offline/pre-start manifest quality selection.
///
/// Spec §8: up to 16 candidates, beam depth 5 / width 12, 10k node budget,
/// every applyMoveV4 counts against the budget, canonical hash dedupe,
/// stable integer-tuple ranking, ordinal tie-break.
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
    required this.nodesExpanded,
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
  final int nodesExpanded;

  /// Profile-aware lexicographic rank (higher is better).
  List<int> rankKeyFor(V4Difficulty profile) {
    final early = earlyTwoPlusDepth == 99 ? 0 : (100 - earlyTwoPlusDepth);
    final hasEarlyTwoPlus = earlyTwoPlusDepth <= kCoeBeamDepth ? 1 : 0;
    switch (profile) {
      case V4Difficulty.easy:
        return [
          fullyProbed ? 1 : 0,
          firstMoveScoringOptions > 0 ? 1 : 0,
          firstMoveTwoPlusOptions > 0 ? 1 : 0,
          early,
          distinctTwoPlusRoots,
          firstMoveTwoPlusOptions,
          maxWaveInProbe,
          totalScoreInProbe,
          firstMoveScoringOptions,
          legalOptionSamples,
          -ordinal,
        ];
      case V4Difficulty.medium:
        // Strategic: early reachable 2+, but avoid Easy-level free first-move combos.
        return [
          fullyProbed ? 1 : 0,
          firstMoveScoringOptions > 0 ? 1 : 0,
          hasEarlyTwoPlus,
          early,
          distinctTwoPlusRoots,
          firstMoveScoringOptions,
          -(firstMoveTwoPlusOptions < 8 ? firstMoveTwoPlusOptions : 8),
          maxWaveInProbe,
          -ordinal,
        ];
      case V4Difficulty.hard:
        // Prefer skill-dependent paths: 2+ exists in probe, but not as free
        // first-move auto-combos / dense cascade boards for casual bots.
        final skillGap =
            distinctTwoPlusRoots > 0 && firstMoveTwoPlusOptions == 0
            ? 2
            : (distinctTwoPlusRoots > 0 ? 1 : 0);
        return [
          fullyProbed ? 1 : 0,
          firstMoveScoringOptions > 0 ? 1 : 0,
          hasEarlyTwoPlus,
          skillGap,
          early,
          -firstMoveTwoPlusOptions,
          -maxWaveInProbe,
          -totalScoreInProbe,
          distinctTwoPlusRoots,
          firstMoveScoringOptions,
          -ordinal,
        ];
    }
  }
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
  return ByteData.sublistView(Uint8List.fromList(digest.bytes))
      .getUint32(0, Endian.big);
}

/// Public COE entry (alias). Prefer this for ranked/practice v2 generation.
GenV2Result generateChallengeV2({
  required V4Difficulty profile,
  required int seed,
  int maxAttempts = 256,
  int maxCandidates = kCoeMaxCandidates,
  int nodeBudget = kCoeNodeBudget,
  int? occupiedOverride,
}) => generateChallengeV2WithOpportunity(
  profile: profile,
  seed: seed,
  maxAttempts: maxAttempts,
  maxCandidates: maxCandidates,
  nodeBudget: nodeBudget,
  occupiedOverride: occupiedOverride,
);

/// Generate via COE: evaluate up to 16 deterministic candidates and pick best.
GenV2Result generateChallengeV2WithOpportunity({
  required V4Difficulty profile,
  required int seed,
  int maxAttempts = 256,
  int maxCandidates = kCoeMaxCandidates,
  int nodeBudget = kCoeNodeBudget,
  int? occupiedOverride,
}) {
  final selected = selectOpportunityManifest(
    profile: profile,
    seed: seed,
    maxAttempts: maxAttempts,
    maxCandidates: maxCandidates,
    nodeBudget: nodeBudget,
    occupiedOverride: occupiedOverride,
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
  int? occupiedOverride,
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
      occupiedOverride: occupiedOverride,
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
    if (best == null ||
        _compareRank(selection.metrics, best.metrics, profile) > 0) {
      best = selection;
    }
  }
  // Fallback: if COE candidates fail, try base seed once (still S0 gated).
  if (best == null) {
    final raw = generateChallengeV2Raw(
      profile: profile,
      seed: seed,
      maxAttempts: maxAttempts,
      occupiedOverride: occupiedOverride,
    );
    if (!raw.ok || raw.state == null || raw.specialIndices == null) return null;
    final metrics = probeCandidate(
      raw.state!,
      ordinal: 0,
      nodeBudget: nodeBudget,
    );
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

int _compareRank(
  CoeCandidateMetrics a,
  CoeCandidateMetrics b,
  V4Difficulty profile,
) {
  final ka = a.rankKeyFor(profile);
  final kb = b.rankKeyFor(profile);
  for (var i = 0; i < ka.length; i++) {
    final d = ka[i].compareTo(kb[i]);
    if (d != 0) return d;
  }
  return 0;
}

typedef _Applied = ({V4Move move, V4MoveApplied result});

/// Geometric legal taps — no engine simulation (does not spend node budget).
List<V4Move> _legalMoveList(V4GameState state) {
  final moves = <V4Move>[];
  if (state.status != V4GameStatus.inProgress) return moves;
  final obstacles = blockedKeySet(state.blocked);
  for (var offer = 0; offer < 3; offer++) {
    if (!state.offers[offer].isSelectable) continue;
    for (var row = 0; row < state.boardSize; row++) {
      for (var col = 0; col < state.boardSize; col++) {
        if (obstacles.contains('$row,$col')) continue;
        if (state.cells[row][col] != null) continue;
        moves.add(V4Move(offerIndex: offer, row: row, col: col));
      }
    }
  }
  return moves;
}

/// Simulate each legal move at most once. Every applyMoveV4 spends one node.
({List<_Applied> applied, int nodesUsed, bool exhausted}) _simulateMoves(
  V4GameState state,
  List<V4Move> moves,
  int remaining,
) {
  final out = <_Applied>[];
  var used = 0;
  for (final move in moves) {
    if (used >= remaining) {
      return (applied: out, nodesUsed: used, exhausted: true);
    }
    used++;
    final result = applyMoveV4(state, move);
    if (result is V4MoveApplied) {
      out.add((move: move, result: result));
    }
  }
  return (applied: out, nodesUsed: used, exhausted: false);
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
  var nodesExpanded = 0;
  var fullyProbed = true;

  void noteTwoPlus(int depth, String? rootKey, int waves, int scoreDelta) {
    if (waves > maxWave) maxWave = waves;
    totalScore += scoreDelta;
    if (waves < 2) return;
    if (depth < earlyTwoPlusDepth) earlyTwoPlusDepth = depth;
    if (rootKey != null) twoPlusRoots.add(rootKey);
  }

  // Depth-0 simulation (also seeds beam children without re-apply).
  final rootMoves = _legalMoveList(initial);
  legalSamples += rootMoves.length;
  final rootEnum = _simulateMoves(initial, rootMoves, remaining);
  remaining -= rootEnum.nodesUsed;
  nodesExpanded += rootEnum.nodesUsed;
  if (rootEnum.exhausted) fullyProbed = false;

  final rootChildren =
      <
        ({V4GameState state, int depth, String rootKey, int score, int waves})
      >[];
  for (final item in rootEnum.applied) {
    final rootKey = '${item.move.offerIndex}:${item.move.row}:${item.move.col}';
    final waves = item.result.waves.length;
    final scoreDelta = item.result.finalState.score - initial.score;
    if (scoreDelta > 0) firstMoveScoring++;
    if (waves >= 2) firstMoveTwoPlus++;
    noteTwoPlus(1, rootKey, waves, scoreDelta);
    rootChildren.add((
      state: item.result.finalState,
      depth: 1,
      rootKey: rootKey,
      score: item.result.finalState.score,
      waves: waves,
    ));
  }

  // Beam search reuses root children; deeper levels expand once per node.
  rootChildren.sort((a, b) {
    final byWave = b.waves.compareTo(a.waves);
    if (byWave != 0) return byWave;
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return stateHashV4(a.state).compareTo(stateHashV4(b.state));
  });
  var beam = [
    for (final n in rootChildren.take(kCoeBeamWidth))
      (state: n.state, depth: n.depth, rootKey: n.rootKey),
  ];

  final seen = <String>{stateHashV4(initial)};
  for (final n in beam) {
    seen.add(stateHashV4(n.state));
  }

  for (var depth = 1; depth < kCoeBeamDepth; depth++) {
    if (beam.isEmpty || remaining <= 0) {
      if (remaining <= 0) fullyProbed = false;
      break;
    }
    final next =
        <
          ({V4GameState state, int depth, String rootKey, int score, int waves})
        >[];
    for (final node in beam) {
      final moves = _legalMoveList(node.state);
      legalSamples += moves.length;
      final expansion = _simulateMoves(node.state, moves, remaining);
      remaining -= expansion.nodesUsed;
      nodesExpanded += expansion.nodesUsed;
      if (expansion.exhausted) fullyProbed = false;
      for (final item in expansion.applied) {
        final hash = stateHashV4(item.result.finalState);
        if (!seen.add(hash)) continue;
        final waves = item.result.waves.length;
        final scoreDelta = item.result.finalState.score - node.state.score;
        noteTwoPlus(node.depth + 1, node.rootKey, waves, scoreDelta);
        next.add((
          state: item.result.finalState,
          depth: node.depth + 1,
          rootKey: node.rootKey,
          score: item.result.finalState.score,
          waves: waves,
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
      for (final n in next.take(kCoeBeamWidth))
        (state: n.state, depth: n.depth, rootKey: n.rootKey),
    ];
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
    nodesExpanded: nodesExpanded,
  );
}
