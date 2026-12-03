import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

const bundledAvatarKeys = [
  'avatar_01',
  'avatar_02',
  'avatar_03',
  'avatar_04',
  'avatar_05',
  'avatar_06',
  'avatar_07',
  'avatar_08',
  'avatar_09',
  'avatar_10',
  'avatar_11',
  'avatar_12',
];

final class PublicShowcaseBadge {
  const PublicShowcaseBadge({
    required this.badgeId,
    required this.earnedCount,
    required this.prestige,
    required this.presentation,
    required this.slot,
  });

  final BadgeId badgeId;
  final int earnedCount;
  final BadgePrestige? prestige;
  final String presentation;
  final int slot;
}

final class PublicTournamentRecord {
  const PublicTournamentRecord({
    required this.difficulty,
    required this.score,
    required this.rulesVersion,
    required this.generatorVersion,
  });

  final String difficulty;
  final int score;
  final String rulesVersion;
  final String generatorVersion;
}

final class OwnPublicSettings {
  const OwnPublicSettings({
    required this.publicId,
    required this.nickname,
    required this.avatarKey,
    required this.profileRevision,
    required this.showcase,
    required this.tournamentRecords,
    required this.tournamentRecordsVisible,
    required this.visibilityTermsAccepted,
    required this.visibilityTermsApproved,
    required this.customAvatarPending,
    this.customAvatarPublic = false,
    this.avatarRevision = 0,
    this.blockedPublicIds = const [],
  });

  final String publicId;
  final String nickname;
  final String avatarKey;
  final int profileRevision;
  final List<PublicShowcaseBadge> showcase;
  final List<PublicTournamentRecord> tournamentRecords;
  final bool tournamentRecordsVisible;
  final bool visibilityTermsAccepted;
  final bool visibilityTermsApproved;
  final bool customAvatarPending;
  final bool customAvatarPublic;
  final int avatarRevision;
  final List<String> blockedPublicIds;
}

bool publicProfileFeatureEnabled({bool? override}) {
  return override ??
      const bool.fromEnvironment('PZD_PUBLIC_PROFILE_ENABLED', defaultValue: false);
}

bool avatarUploadsEnabled({bool? override}) {
  return override ??
      const bool.fromEnvironment('PZD_AVATAR_UGC_ENABLED', defaultValue: false);
}

bool publicProfileOwnsEpoch({
  required bool mounted,
  required int startedEpoch,
  required int currentEpoch,
}) {
  return mounted && startedEpoch == currentEpoch;
}

bool shouldUploadAvatar({
  required bool uploadsEnabled,
  required bool ownsEpoch,
  required bool hasPreview,
}) {
  return uploadsEnabled && ownsEpoch && hasPreview;
}

/// Removes one blocked player from the leaderboard payload already on screen.
Map<String, Object?> stripBlockedLeaderboardIdentity(
  Map<String, Object?> source,
  String publicId,
) {
  Object? strip(Object? value) {
    if (value is Map && value['publicId']?.toString() == publicId) {
      return {
        for (final entry in value.entries)
          if (entry.key != 'publicId' &&
              entry.key != 'nickname' &&
              entry.key != 'avatarKey')
            entry.key: entry.value,
        'identityHidden': true,
      };
    }
    if (value is List) {
      return [for (final item in value) strip(item)];
    }
    return value;
  }

  return {
    for (final entry in source.entries) entry.key: strip(entry.value),
  };
}

/// Keeps rank and score from a late payload and drops identities blocked since.
Map<String, Object?> fenceLeaderboardPayload(
  Map<String, Object?> payload,
  Set<String> blockedPublicIds,
) {
  var next = payload;
  for (final publicId in blockedPublicIds) {
    next = stripBlockedLeaderboardIdentity(next, publicId);
  }
  return next;
}

/// Identity shown on the signed-in profile. Cleared on account change.
final class PublicProfileCache {
  PublicProfileCache._();

  static final instance = PublicProfileCache._();
  int epoch = -1;
  OwnPublicSettings? own;

  void invalidate(int epoch) {
    this.epoch = epoch;
    own = null;
  }
}

final class PublicPlayerProfile {
  const PublicPlayerProfile({
    required this.publicId,
    required this.nickname,
    required this.avatarKey,
    this.customAvatarPublic = false,
    this.avatarRevision = 0,
    required this.showcase,
    required this.tournamentRecords,
  });

  final String publicId;
  final String nickname;
  final String avatarKey;
  final bool customAvatarPublic;
  final int avatarRevision;
  final List<PublicShowcaseBadge> showcase;
  final List<PublicTournamentRecord> tournamentRecords;
}

List<PublicShowcaseBadge> _showcase(Object? raw) {
  if (raw is! List) return const [];
  final items = <PublicShowcaseBadge>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final badgeId = BadgeId.tryParse(entry['badgeId']?.toString());
    if (badgeId == null) continue;
    final count = entry['earnedCount'];
    items.add(
      PublicShowcaseBadge(
        badgeId: badgeId,
        earnedCount: count is num ? count.toInt() : 0,
        prestige: BadgePrestige.tryParse(entry['prestige']?.toString()),
        presentation: entry['presentation']?.toString() ?? 'activity',
        slot: entry['slot'] is num ? (entry['slot'] as num).toInt() : items.length + 1,
      ),
    );
  }
  return items;
}

List<PublicTournamentRecord> _records(Object? raw) {
  if (raw is! List) return const [];
  final items = <PublicTournamentRecord>[];
  for (final entry in raw) {
    if (entry is! Map) continue;
    final score = entry['score'];
    if (score is! num) continue;
    items.add(
      PublicTournamentRecord(
        difficulty: entry['difficulty']?.toString() ?? '',
        score: score.toInt(),
        rulesVersion: entry['rulesVersion']?.toString() ?? '',
        generatorVersion: entry['generatorVersion']?.toString() ?? '',
      ),
    );
  }
  return items;
}

OwnPublicSettings? parseOwnPublicSettings(Object? json) {
  if (json is! Map) return null;
  final publicId = json['publicId']?.toString() ?? '';
  final nickname = json['nickname']?.toString() ?? '';
  final revision = json['profileRevision'];
  if (publicId.isEmpty || nickname.isEmpty || revision is! num) return null;
  return OwnPublicSettings(
    publicId: publicId,
    nickname: nickname,
    avatarKey: json['avatarKey']?.toString() ?? 'avatar_01',
    profileRevision: revision.toInt(),
    showcase: _showcase(json['showcase']),
    tournamentRecords: json['tournamentRecordsVisible'] == true
        ? _records(json['tournamentRecords'])
        : const [],
    tournamentRecordsVisible: json['tournamentRecordsVisible'] == true,
    visibilityTermsAccepted: json['visibilityTermsAccepted'] == true,
    visibilityTermsApproved: json['visibilityTermsApproved'] == true,
    customAvatarPending: json['customAvatarPending'] == true,
    customAvatarPublic: json['customAvatarPublic'] == true,
    avatarRevision: json['avatarRevision'] is num
        ? (json['avatarRevision'] as num).toInt()
        : 0,
    blockedPublicIds: [
      for (final item in json['blockedPublicIds'] is List
          ? json['blockedPublicIds'] as List
          : const [])
        if (item != null) item.toString(),
    ],
  );
}

PublicPlayerProfile? parsePublicPlayerProfile(Object? json) {
  if (json is! Map) return null;
  final publicId = json['publicId']?.toString() ?? '';
  final nickname = json['nickname']?.toString() ?? '';
  if (publicId.isEmpty || nickname.isEmpty) return null;
  return PublicPlayerProfile(
    publicId: publicId,
    nickname: nickname,
    avatarKey: json['avatarKey']?.toString() ?? 'avatar_01',
    customAvatarPublic: json['customAvatarPublic'] == true,
    avatarRevision: json['avatarRevision'] is num
        ? (json['avatarRevision'] as num).toInt()
        : 0,
    showcase: _showcase(json['showcase']),
    tournamentRecords: _records(json['tournamentRecords']),
  );
}

/// Account-scoped public profile calls. Does not open a tournament session.
final class PublicProfileApi {
  const PublicProfileApi(this.api);

  final UatApi api;

  Future<UatHttpResult> loadOwn() => api.get('/v1/profile/me/public-settings');

  Future<UatHttpResult> saveOwn(Map<String, Object?> body) =>
      api.patchJson('/v1/profile/me/public-settings', body);

  Future<UatHttpResult> loadPlayer(String publicId) =>
      api.get('/v1/players/$publicId/profile');

  Future<UatHttpResult> report(String publicId, String reasonCode) =>
      api.post('/v1/players/$publicId/reports', {'reasonCode': reasonCode});

  Future<UatHttpResult> block(String publicId) =>
      api.put('/v1/players/$publicId/block');

  Future<UatHttpResult> unblock(String publicId) =>
      api.delete('/v1/players/$publicId/block');

  Future<UatHttpResult> uploadAvatar(List<int> bytes) =>
      api.putBytes('/v1/profile/me/avatar', bytes);

  Future<UatHttpResult> deleteAvatar() => api.delete('/v1/profile/me/avatar');
}
