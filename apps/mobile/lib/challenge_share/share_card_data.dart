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

enum TournamentSharePeriod { daily, weekly }

/// Only server-published result or the authenticated self ranking may enter.
final class TournamentShareData {
  const TournamentShareData._({
    required this.period,
    required this.date,
    required this.category,
    required this.score,
    required this.isFinal,
    this.rank,
    this.completed,
  });

  final TournamentSharePeriod period;
  final String date;
  final String category;
  final int score;
  final bool isFinal;
  final int? rank;
  final int? completed;

  static bool _validDate(Object? raw) {
    if (raw is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) {
      return false;
    }
    final date = DateTime.tryParse(raw);
    return date != null && date.toIso8601String().startsWith(raw);
  }

  static TournamentShareData? fromPublished({
    required Map<String, Object?> result,
    required String? date,
    required bool verified,
  }) {
    final score = result['all'];
    final games = result['games'];
    // Cached Home summaries have no subgame array; never treat them as proof.
    if (!verified || date == null || !_validDate(date) ||
        result['originalUtcDate'] != date || score is! int || score < 0 || games is! List || games.length != 6) {
      return null;
    }
    const labels = {'E1', 'E2', 'E3', 'M1', 'M2', 'H1'};
    final found = <String>{};
    var sum = 0;
    for (final game in games) {
      if (game is! Map) return null;
      final label = game['label'];
      final points = game['score'];
      if (label is! String || !labels.contains(label) ||
          !found.add(label) || points is! int || points < 0) {
        return null;
      }
      sum += points;
    }
    if (sum != score) return null;
    return TournamentShareData._(
      period: TournamentSharePeriod.daily,
      date: date,
      category: 'ALL',
      score: score,
      isFinal: false,
      completed: games.length,
    );
  }

  static TournamentShareData? fromLeaderboard({
    required Map<String, Object?> board,
    required bool weekly,
    required String expectedCategory,
    required String? expectedPeriod,
    required bool verified,
  }) {
    final period = board['period'];
    final self = board['self'];
    final state = board['state'];
    if (!verified || !_validDate(period) || period != expectedPeriod ||
        board['category'] != expectedCategory ||
        !const {'ALL', 'EASY', 'MEDIUM', 'HARD'}.contains(expectedCategory) ||
        board['board'] != (weekly ? 'weekly' : 'daily') ||
        (state != 'PROVISIONAL' && state != 'FINAL') || self is! Map) {
      return null;
    }
    final score = self['score'];
    final rank = self['rank'];
    if (score is! int || score < 0 || rank is! int || rank <= 0) return null;
    return TournamentShareData._(
      period: weekly ? TournamentSharePeriod.weekly : TournamentSharePeriod.daily,
      date: period as String,
      category: expectedCategory,
      score: score,
      isFinal: state == 'FINAL',
      rank: rank,
    );
  }
}
