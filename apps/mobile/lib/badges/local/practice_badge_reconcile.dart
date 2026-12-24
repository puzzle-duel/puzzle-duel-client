import 'package:puzzle_duel_mobile/badges/domain/badge_milestones.dart';
import 'package:puzzle_duel_mobile/badges/local/local_badge_ledger.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';

/// Rebuild missing guest-compatible badge evidence from completed practice
/// history. Original completion timestamps are preserved. Ad UAT seed ledgers
/// are never read here.
Future<int> reconcilePracticeBadgeHistory({
  required LocalBadgeLedger ledger,
  required Iterable<PracticeRecord> records,
  PracticeIdentityScope? expectedScope,
  bool Function()? stillActive,
}) async {
  var recorded = 0;
  for (final record in records) {
    if (stillActive != null && !stillActive()) return recorded;
    if (record.sessionId.isEmpty || record.terminalReason.trim().isEmpty) {
      continue;
    }
    if (!BadgeMilestones.isSupportedPracticePair(
      record.rulesVersion,
      record.generatorVersion,
    )) {
      continue;
    }
    final completedAt = DateTime.tryParse(record.completedAt)?.toUtc();
    if (completedAt == null) continue;
    await ledger.recordPracticeCompletion(
      completionId: record.sessionId,
      completedAtMs: completedAt.millisecondsSinceEpoch,
      difficulty: record.difficulty,
      rulesVersion: record.rulesVersion,
      generatorVersion: record.generatorVersion,
      expectedScope: expectedScope,
    );
    recorded += 1;
  }
  return recorded;
}
