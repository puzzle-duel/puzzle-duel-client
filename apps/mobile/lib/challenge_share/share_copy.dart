import 'package:puzzle_duel_mobile/challenge_share/share_card_data.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Reuse the app-selected locale and existing number formatter.
extension ChallengeShareCopy on TournamentCopy {
  String get shareTournamentHeadline =>
      pick('Duel in the tournament!', 'Turnuvada kozlarını paylaş!');

  String shareRecordHeadline(RecordShareData data) => data.isRecord
      ? pick('Can you beat my record?', 'Rekorumu geçebilir misin?')
      : pick('Can you beat my score?', 'Skorumu geçebilir misin?');

  String get shareChallenge => pick('Take the challenge', 'Meydan Oku');
  String get shareAction => pick('Share', 'Paylaş');
  String get shareCopyLink => pick('Copy Link', 'Linki Kopyala');
  String get shareTotalScore => pick('Total Score', 'Toplam Skor');
  String get shareRank => pick('Rank', 'Sıralama');
  String get shareCompleted => pick('Completed', 'Tamamlanan');
  String shareRecordScoreLabel(RecordShareData data) =>
      data.isRecord ? pick('Best Score', 'Rekor') : pick('Score', 'Skor');

  String shareRecordMode(RecordShareData data) => switch (data.mode) {
    ShareRecordMode.practice => pick('Practice', 'Pratik'),
    ShareRecordMode.tournament => pick('Tournament', 'Turnuva'),
  };
}
