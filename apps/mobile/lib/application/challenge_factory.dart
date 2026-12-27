import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Thin adapter over the pure Dart challenge generators.
///
/// Does not invent scores, cascades, or pieces. Typed generation failures are
/// returned unchanged. Practice combo-friendly generation is a separate
/// identity and never mutates `gen-001.v1`.
final class ChallengeFactory {
  const ChallengeFactory();

  /// Builds a deterministic legacy `gen-001.v1` challenge.
  ChallengeGenerationResult generate({
    required DifficultyProfile profile,
    required int seed,
  }) {
    return generateChallenge(ChallengeGenerationConfig.profile(profile), seed);
  }

  /// Fixed-supply Practice combo baseline (`gen-001.practice-combo.v1`).
  PracticeComboGenerationResult generatePracticeCombo({
    required DifficultyProfile profile,
    required int seed,
  }) {
    return generatePracticeComboChallenge(difficulty: profile, seed: seed);
  }

  /// Adaptive-supply Practice candidate (C/D).
  PracticeAdaptiveGenerationResult generatePracticeAdaptive({
    required DifficultyProfile profile,
    required int seed,
    PracticeAdaptiveVariant variant = PracticeAdaptiveVariant.standard,
  }) {
    return generatePracticeAdaptiveChallenge(
      difficulty: profile,
      seed: seed,
      variant: variant,
    );
  }

  /// Dynamic Fun Director Practice candidate (E).
  PracticeDynamicFunGenerationResult generatePracticeDynamicFun({
    required DifficultyProfile profile,
    required int seed,
    DynamicFunAblation ablation = DynamicFunAblation.full,
  }) {
    return generatePracticeDynamicFunChallenge(
      difficulty: profile,
      seed: seed,
      ablation: ablation,
    );
  }

  /// Final shared geometry without fixed obstacles.
  PracticeDynamicFunGenerationResult generateFinalPatternPractice({
    required DifficultyProfile profile,
    required int seed,
  }) {
    return generateFinalPatternPracticeChallenge(
      difficulty: profile,
      seed: seed,
    );
  }

  /// Historical shared geometry.
  PracticeDynamicFunGenerationResult generateSharedPatternPractice({
    required DifficultyProfile profile,
    required int seed,
  }) {
    return generateSharedPatternPracticeChallenge(
      difficulty: profile,
      seed: seed,
    );
  }
}
