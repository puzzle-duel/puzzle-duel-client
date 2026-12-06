
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';

void main() {
  test('stripBlockedLeaderboardIdentity removes nickname and photo fields', () {
    final next = stripBlockedLeaderboardIdentity(
      {
        'rows': [
          {
            'publicId': 'aaa',
            'nickname': 'Ada',
            'avatarKey': 'avatar_02',
            'providerPhotoUrl': 'https://lh3.googleusercontent.com/a/ok',
            'score': 10,
          },
        ],
      },
      'aaa',
    );
    final row = (next['rows'] as List).first as Map;
    expect(row['identityHidden'], isTrue);
    expect(row.containsKey('publicId'), isFalse);
    expect(row.containsKey('nickname'), isFalse);
    expect(row.containsKey('providerPhotoUrl'), isFalse);
    expect(row['score'], 10);
  });

  test('parseOwnPublicSettings reads providerPhotoUrl and ignores UGC flags', () {
    final parsed = parseOwnPublicSettings({
      'publicId': '11111111-1111-4111-8111-111111111111',
      'nickname': 'Ada',
      'profileRevision': 3,
      'providerPhotoUrl': 'https://lh3.googleusercontent.com/a/ok',
      'customAvatarPending': true,
      'customAvatarPublic': true,
      'showcase': [],
      'tournamentRecords': [],
      'tournamentRecordsVisible': true,
      'visibilityTermsAccepted': true,
      'visibilityTermsApproved': true,
      'blockedPublicIds': <String>[],
    });
    expect(parsed, isNotNull);
    expect(parsed!.providerPhotoUrl, 'https://lh3.googleusercontent.com/a/ok');
    expect(parsed.nickname, 'Ada');
  });

  test('publicProfileOwnsEpoch fences stale account generations', () {
    expect(
      publicProfileOwnsEpoch(mounted: true, startedEpoch: 2, currentEpoch: 2),
      isTrue,
    );
    expect(
      publicProfileOwnsEpoch(mounted: true, startedEpoch: 2, currentEpoch: 3),
      isFalse,
    );
    expect(
      publicProfileOwnsEpoch(mounted: false, startedEpoch: 2, currentEpoch: 2),
      isFalse,
    );
  });
}
