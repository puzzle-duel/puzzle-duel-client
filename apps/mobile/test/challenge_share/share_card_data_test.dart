import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_card_data.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_copy.dart';
import 'package:puzzle_duel_mobile/tournament/personal_records_repository.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

PersonalRecordCardModel record({
  PersonalRecordDisplaySource? source = PersonalRecordDisplaySource.practice,
  String difficulty = 'hard',
  int score = 2350,
  bool localOnly = false,
  String? rulesVersion,
}) => PersonalRecordCardModel(
  difficulty: difficulty,
  score: score,
  rulesVersion: rulesVersion ??
      (source == PersonalRecordDisplaySource.tournament
          ? personalRecordsTournamentRules
          : personalRecordsPracticeRules),
  generatorVersion: personalRecordsPracticeGenerator,
  displaySource: source,
  localOnly: localOnly,
);

RecordShareData? mapped(PersonalRecordCardModel? value, {
  bool current = true,
  bool verified = true,
}) => RecordShareData.fromProfile(
  value,
  currentScopeConfirmed: current,
  verifiedAccount: verified,
);

void main() {
  test('export sizes do not depend on device or pixel ratio', () {
    expect(ShareExportFormat.story.width, 1080);
    expect(ShareExportFormat.story.height, 1920);
    expect(ShareExportFormat.story.aspectRatio, 9 / 16);
    expect(ShareExportFormat.post.aspectRatio, 4 / 5);
    expect(ShareExportFormat.feed.aspectRatio, 16 / 9);
    expect(ShareExportFormat.feed.width, 1200);
    expect(ShareExportFormat.feed.height, 675);
  });

  test('profile preserves individual board mode and real difficulty', () {
    final practice = mapped(record(localOnly: true), verified: false)!;
    expect(practice.mode, ShareRecordMode.practice);
    expect(practice.boardSize, 7);
    expect(practice.score, 2350);
    expect(practice.isRecord, isTrue);
    final tournament = mapped(record(
      source: PersonalRecordDisplaySource.tournament,
      difficulty: 'easy',
    ))!;
    expect(tournament.mode, ShareRecordMode.tournament);
    expect(tournament.boardSize, 5);
  });

  test('profile fails closed for unknown provenance and old account', () {
    expect(mapped(null), isNull);
    expect(mapped(record(source: null)), isNull);
    expect(mapped(record(), current: false), isNull);
    expect(mapped(record(score: -1)), isNull);
    expect(mapped(record(difficulty: 'monster')), isNull);
    expect(mapped(record(rulesVersion: 'unknown')), isNull);
    expect(mapped(record(source: PersonalRecordDisplaySource.tournament),
        verified: false), isNull);
    expect(mapped(record(source: PersonalRecordDisplaySource.tournament,
        localOnly: true)), isNull);
  });

  test('All derives the actual winning source and copy preserves locale', () {
    final p = record(score: 1000);
    final t = record(
      source: PersonalRecordDisplaySource.tournament,
      score: 1250000,
    );
    final all = PersonalRecordsRepository.deriveAllSegment(
      practice: {'hard': p},
      tournament: {'hard': t},
    );
    final data = mapped(all['hard'])!;
    const tr = TournamentCopy(Locale('tr'));
    const en = TournamentCopy(Locale('en'));
    expect(data.mode, ShareRecordMode.tournament);
    expect(data.difficulty, DifficultyProfile.hard);
    expect(tr.shareRecordMode(data), 'Turnuva');
    expect(en.shareRecordMode(data), 'Tournament');
    expect(tr.shareRecordHeadline(data), 'Rekorumu geçebilir misin?');
    expect(en.shareRecordHeadline(data), 'Can you beat my record?');
    expect(tr.groupedScore(data.score), '1.250.000');
    expect(en.groupedScore(data.score), '1,250,000');
    expect(tr.shareTournamentHeadline, 'Turnuvada kozlarını paylaş!');
    expect(en.shareTournamentHeadline, 'Duel in the tournament!');
  });
}
