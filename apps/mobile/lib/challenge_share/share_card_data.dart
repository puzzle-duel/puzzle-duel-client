import 'package:puzzle_duel_mobile/tournament/personal_records_repository.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Share artwork dimensions are independent of the preview device and DPR.
enum ShareExportFormat {
  story(1080, 1920),
  post(1080, 1350),
  feed(1200, 675);

  const ShareExportFormat(this.width, this.height);
  final int width;
  final int height;

  double get aspectRatio => width / height;
}

enum ShareRecordMode { practice, tournament }

/// Individual board result only; never a daily/weekly aggregate.
/// Contains no account, session, completion, or credential identifiers.
/// The caller must separately verify current account ownership/generation.
final class RecordShareData {
  const RecordShareData._({
    required this.mode,
    required this.difficulty,
    required this.score,
    required this.isRecord,
  });

  final ShareRecordMode mode;
  final DifficultyProfile difficulty;
  final int score;
  final bool isRecord;

  int get boardSize => difficulty.boardSize;

  /// Use the completed game's canonical state and the *pre-completion* best.
  /// A null previous best means no previous record only when known, not pending.
  static RecordShareData? fromCompletedPractice({
    required GameState state,
    required DifficultyProfile difficulty,
    required bool previousBestKnown,
    required int? previousBest,
  }) {
    if (state.status != GameStatus.ended ||
        state.score < 0 ||
        state.boardSize != difficulty.boardSize ||
        (previousBest != null && previousBest < 0)) {
      return null;
    }
    return RecordShareData._(
      mode: ShareRecordMode.practice,
      difficulty: difficulty,
      score: state.score,
      isRecord:
          previousBestKnown &&
          (previousBest == null || state.score > previousBest),
    );
  }

  /// Uses existing profile provenance, never the selected tab or score alone.
  /// A caller must not pass a record from an old account or a pending snapshot.
  static RecordShareData? fromProfile(
    PersonalRecordCardModel? record, {
    required bool currentScopeConfirmed,
    required bool verifiedAccount,
  }) {
    if (!currentScopeConfirmed || record == null || record.score < 0) {
      return null;
    }
    final difficulty = DifficultyProfile.tryParse(record.difficulty);
    if (difficulty == null) return null;
    final source = record.displaySource;
    if (source == null) return null;
    final tournament = source == PersonalRecordDisplaySource.tournament;
    if (tournament && (!verifiedAccount || record.localOnly)) return null;
    final expectedRules = tournament
        ? personalRecordsTournamentRules
        : personalRecordsPracticeRules;
    final expectedGenerator = tournament
        ? personalRecordsTournamentGenerator
        : personalRecordsPracticeGenerator;
    if (record.rulesVersion != expectedRules ||
        record.generatorVersion != expectedGenerator) {
      return null;
    }
    return RecordShareData._(
      mode: tournament ? ShareRecordMode.tournament : ShareRecordMode.practice,
      difficulty: difficulty,
      score: record.score,
      isRecord: true,
    );
  }
}
