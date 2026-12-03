import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/tournament/approved_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';

void main() {
  test('a block strips that leaderboard identity immediately', () {
    final next = stripBlockedLeaderboardIdentity({
      'rows': [
        {'publicId': 'aaa', 'nickname': 'Ada', 'avatarKey': 'avatar_02', 'score': 10},
        {'publicId': 'bbb', 'nickname': 'Bea', 'score': 9},
      ],
    }, 'aaa');
    final rows = next['rows'] as List;
    final hidden = rows.first as Map;
    expect(hidden['identityHidden'], isTrue);
    expect(hidden.containsKey('nickname'), isFalse);
    expect(hidden.containsKey('publicId'), isFalse);
    expect(hidden['score'], 10);
    expect((rows[1] as Map)['nickname'], 'Bea');
  });

  test('a late leaderboard payload keeps score and drops a blocked identity', () {
    final fenced = fenceLeaderboardPayload({
      'rows': [
        {'publicId': 'aaa', 'nickname': 'Ada', 'avatarKey': 'avatar_02', 'score': 10, 'rank': 1},
      ],
    }, {'aaa'});
    final row = ((fenced['rows'] as List).first) as Map;
    expect(row['score'], 10);
    expect(row['rank'], 1);
    expect(row['identityHidden'], isTrue);
    expect(row.containsKey('nickname'), isFalse);
  });

  test('approved avatar cache is bounded by account and revision', () {
    ApprovedAvatarCache.instance.clear();
    final generation = ApprovedAvatarCache.instance.generation;
    ApprovedAvatarCache.instance.store(
      generation: generation,
      epoch: 1,
      origin: 'https://84-13-66-211.sslip.io',
      publicId: 'p',
      revision: 2,
      thumb: true,
      bytes: Uint8List.fromList([0xff, 0xd8, 1]),
    );
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 1,
        origin: 'https://84-13-66-211.sslip.io',
        publicId: 'p',
        revision: 2,
        thumb: true,
      ),
      isNotNull,
    );
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 2,
        origin: 'https://84-13-66-211.sslip.io',
        publicId: 'p',
        revision: 2,
        thumb: true,
      ),
      isNull,
    );
    ApprovedAvatarCache.instance.invalidate('p');
    ApprovedAvatarCache.instance.store(
      generation: generation,
      epoch: 1,
      origin: 'https://84-13-66-211.sslip.io',
      publicId: 'p',
      revision: 2,
      thumb: true,
      bytes: Uint8List.fromList([0xff, 0xd8, 1]),
    );
    expect(
      ApprovedAvatarCache.instance.read(
        epoch: 1,
        origin: 'https://84-13-66-211.sslip.io',
        publicId: 'p',
        revision: 2,
        thumb: true,
      ),
      isNull,
    );
  });

  test('public profile parser keeps verified records and practice presentation', () {
    final profile = parsePublicPlayerProfile({
      'publicId': '11111111-1111-4111-8111-111111111111',
      'nickname': 'Ada',
      'avatarKey': 'avatar_04',
      'showcase': [
        {
          'slot': 1,
          'badgeId': 'practice_master',
          'earnedCount': 2,
          'prestige': 'bronze',
          'presentation': 'practice',
        },
      ],
      'tournamentRecords': [
        {
          'difficulty': 'easy',
          'score': 120,
          'rulesVersion': 'core-001.v3',
          'generatorVersion': 'gen-001.v1',
        },
      ],
    });
    expect(profile?.nickname, 'Ada');
    expect(profile?.showcase.single.badgeId, BadgeId.practiceMaster);
    expect(profile?.showcase.single.presentation, 'practice');
    expect(profile?.tournamentRecords.single.score, 120);
    expect(parsePublicPlayerProfile({'nickname': 'hidden'}), isNull);
  });

  test('guest own settings hide tournament records unless the server says so', () {
    final own = parseOwnPublicSettings({
      'publicId': '22222222-2222-4222-8222-222222222222',
      'nickname': 'P-ab12cd',
      'avatarKey': 'avatar_01',
      'profileRevision': 1,
      'tournamentRecordsVisible': false,
      'tournamentRecords': [
        {'difficulty': 'hard', 'score': 9, 'rulesVersion': 'x', 'generatorVersion': 'y'},
      ],
    });
    expect(own?.tournamentRecordsVisible, isFalse);
    expect(own?.tournamentRecords, isEmpty);
    expect(own?.visibilityTermsApproved, isFalse);
  });

  test('public profile flags and avatar upload stay disabled by default', () {
    expect(publicProfileFeatureEnabled(), isFalse);
    expect(avatarUploadsEnabled(), isFalse);
    expect(
      publicProfileOwnsEpoch(mounted: true, startedEpoch: 1, currentEpoch: 1),
      isTrue,
    );
    expect(
      publicProfileOwnsEpoch(mounted: true, startedEpoch: 1, currentEpoch: 2),
      isFalse,
    );
    expect(
      shouldUploadAvatar(uploadsEnabled: false, ownsEpoch: true, hasPreview: true),
      isFalse,
    );
    expect(
      shouldUploadAvatar(uploadsEnabled: true, ownsEpoch: false, hasPreview: true),
      isFalse,
    );
    final cache = PublicProfileCache.instance;
    cache.epoch = 4;
    cache.invalidate(5);
    expect(cache.own, isNull);
    expect(cache.epoch, 5);
  });
}
