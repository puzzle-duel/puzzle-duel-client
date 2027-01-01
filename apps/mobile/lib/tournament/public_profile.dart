import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

/// Public projection only — never includes XP totals or progress.
final class PublicProgression {
  const PublicProgression({required this.level, required this.frameTier});

  final int level;
  final ProfileFrameTier frameTier;
}

/// Own-account progression detail from server.
final class PrivateProgression {
  const PrivateProgression({
    required this.level,
    required this.frameTier,
    required this.totalXP,
    required this.xpIntoLevel,
    required this.xpRequiredForNextLevel,
    required this.ruleVersion,
    required this.revision,
  });

  final int level;
  final ProfileFrameTier frameTier;
  final int totalXP;
  final int xpIntoLevel;
  final int xpRequiredForNextLevel;
  final String ruleVersion;
  final int revision;

  PublicProgression get asPublic =>
      PublicProgression(level: level, frameTier: frameTier);
}

bool playerProgressionFeatureEnabled({bool? override}) {
  return override ?? true;
}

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
    required this.profileRevision,
    required this.showcase,
    required this.tournamentRecords,
    required this.tournamentRecordsVisible,
    required this.visibilityTermsAccepted,
    required this.visibilityTermsApproved,
    this.providerPhotoUrl,
    this.blockedPublicIds = const [],
    this.progression,
    this.leagueId,
    this.leagueDivision = 0,
  });

  OwnPublicSettings withProgression(PrivateProgression? progression) {
    return OwnPublicSettings(
      publicId: publicId,
      nickname: nickname,
      profileRevision: profileRevision,
      showcase: showcase,
      tournamentRecords: tournamentRecords,
      tournamentRecordsVisible: tournamentRecordsVisible,
      visibilityTermsAccepted: visibilityTermsAccepted,
      visibilityTermsApproved: visibilityTermsApproved,
      providerPhotoUrl: providerPhotoUrl,
      blockedPublicIds: blockedPublicIds,
      progression: progression,
      leagueId: leagueId,
      leagueDivision: leagueDivision,
    );
  }

  final String publicId;
  final String nickname;
  final int profileRevision;
  final List<PublicShowcaseBadge> showcase;
  final List<PublicTournamentRecord> tournamentRecords;
  final bool tournamentRecordsVisible;
  final bool visibilityTermsAccepted;
  final bool visibilityTermsApproved;
  final String? providerPhotoUrl;
  final List<String> blockedPublicIds;
  final PrivateProgression? progression;
  final String? leagueId;
  final int leagueDivision;
}

bool publicProfileFeatureEnabled({bool? override}) {
  return override ?? true;
}

bool publicProfileOwnsEpoch({
  required bool mounted,
  required int startedEpoch,
  required int currentEpoch,
}) {
  return mounted && startedEpoch == currentEpoch;
}

/// A blip may keep the last projection for the same account.
/// 401/403/404, a 200 that does not parse, and other access failures must not.
bool publicProfileRefreshIsTransient({
  required int status,
  required bool parsed,
  UatFailureCategory category = UatFailureCategory.ok,
}) {
  if (parsed && status == 200) return false;
  if (status == 200 ||
      status == 401 ||
      status == 403 ||
      status == 404 ||
      category == UatFailureCategory.unauthenticated ||
      category == UatFailureCategory.malformed) {
    return false;
  }
  if (status == 0 || status == 408 || status == 429 || status >= 500) {
    return true;
  }
  if (category == UatFailureCategory.offline ||
      category == UatFailureCategory.connectTimeout ||
      category == UatFailureCategory.responseTimeout ||
      category == UatFailureCategory.server) {
    return true;
  }
  if (status >= 400 && status < 500) return false;
  return true;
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
              entry.key != 'avatarKey' &&
              entry.key != 'providerPhotoUrl' &&
              entry.key != 'level' &&
              entry.key != 'frameTier' &&
              entry.key != 'progression')
            entry.key: entry.value,
        'identityHidden': true,
      };
    }
    if (value is List) {
      return [for (final item in value) strip(item)];
    }
    return value;
  }

  return {for (final entry in source.entries) entry.key: strip(entry.value)};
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
final class PublicProfileCache extends ChangeNotifier {
  PublicProfileCache._();

  static final instance = PublicProfileCache._();
  int epoch = -1;
  OwnPublicSettings? own;

  // A verified receipt can arrive before the own-settings GET. Retain the
  // entire account-bound progression snapshot, not only its frame tier.
  PrivateProgression? _confirmedProgression;

  PrivateProgression? progressionForEpoch(int epoch) =>
      this.epoch == epoch ? _confirmedProgression ?? own?.progression : null;

  /// Tier learned from an authoritative award before a profile snapshot exists.
  ProfileFrameTier? awardTier;

  void invalidate(int epoch) {
    this.epoch = epoch;
    own = null;
    _confirmedProgression = null;
    awardTier = null;
    notifyListeners();
  }

  /// Publishes settings only for the current account epoch.
  void publish(int epoch, OwnPublicSettings settings) {
    if (this.epoch != -1 && this.epoch != epoch) return;
    this.epoch = epoch;
    final incoming = settings.progression;
    final current = _confirmedProgression ?? own?.progression;
    final selected = current != null &&
            (incoming == null || current.revision >= incoming.revision)
        ? current
        : incoming;
    _confirmedProgression = selected;
    own = selected == incoming ? settings : settings.withProgression(selected);
    awardTier = selected?.frameTier ?? awardTier;
    notifyListeners();
  }

  /// Applies a newer progression snapshot for [epoch] without a profile GET.
  ///
  /// A mismatched epoch is dropped. An older revision does not replace a
  /// newer snapshot. The gameplay session is not involved.
  void replaceProgression(int epoch, PrivateProgression progression) {
    if (this.epoch != -1 && this.epoch != epoch) return;
    final current = _confirmedProgression ?? own?.progression;
    if (current != null && current.revision >= progression.revision) return;
    this.epoch = epoch;
    _confirmedProgression = progression;
    awardTier = progression.frameTier;
    final settings = own;
    if (settings != null) {
      own = settings.withProgression(progression);
    }
    notifyListeners();
  }

  ProfileFrameTier? tierForEpoch(int epoch) {
    if (this.epoch != epoch) return null;
    return presentationFrameTier(
      verified: true,
      leagueId: own?.leagueId,
    );
  }

  bool hidesLeagueOrnamentForEpoch(int epoch) {
    if (this.epoch != epoch) return false;
    return leagueHidesOrnament(own?.leagueId);
  }
}

/// One in-flight `GET /v1/profile/me/public-settings` per account epoch.
///
/// Practice and Tournament join this flight. A completed snapshot is reused.
/// A failed attempt is not repeated until the account epoch changes or a
/// caller passes [force] (profile refresh). Guest calls do not hit the network.
final class OwnPublicSettingsCoordinator {
  OwnPublicSettingsCoordinator._();

  static final instance = OwnPublicSettingsCoordinator._();

  Future<UatHttpResult>? _flight;
  UatApi? _flightApi;
  int _flightEpoch = -1;
  int _token = 0;
  int? _failedEpoch;
  UatHttpResult? _failedResult;

  void reset() {
    _token++;
    _flight = null;
    _flightApi = null;
    _flightEpoch = -1;
    _failedEpoch = null;
    _failedResult = null;
  }

  Future<UatHttpResult?> load({
    required UatApi api,
    required int epoch,
    required bool verified,
    bool force = false,
    bool? progressionEnabled,
  }) {
    final enabled = progressionEnabled ?? playerProgressionFeatureEnabled();
    if (!verified || !enabled) return Future<UatHttpResult?>.value(null);
    final cache = PublicProfileCache.instance;
    if (!force &&
        cache.epoch == epoch &&
        (cache.own != null || cache.awardTier != null)) {
      return Future<UatHttpResult?>.value(null);
    }
    return fetch(
      api: api,
      epoch: epoch,
      force: force,
      progressionEnabled: enabled,
    );
  }

  /// Shared profile GET. Joins an in-flight request for [epoch].
  ///
  /// Profile screens pass [force] so a latched gameplay failure can still
  /// refresh. Gameplay does not.
  Future<UatHttpResult> fetch({
    required UatApi api,
    required int epoch,
    bool force = false,
    bool? progressionEnabled,
  }) {
    if (_flight != null &&
        _flightEpoch == epoch &&
        identical(_flightApi, api)) {
      return _flight!;
    }
    if (!force && _failedEpoch == epoch && _failedResult != null) {
      return Future<UatHttpResult>.value(_failedResult!);
    }
    final token = ++_token;
    final future = PublicProfileApi(api).loadOwn();
    _flight = future;
    _flightApi = api;
    _flightEpoch = epoch;
    return future
        .then((result) {
          if (token != _token) return result;
          if (result.status == 200) {
            final parsed = parseOwnPublicSettings(
              result.json,
              progressionEnabled: progressionEnabled,
            );
            if (parsed != null) {
              _failedEpoch = null;
              _failedResult = null;
              PublicProfileCache.instance.publish(epoch, parsed);
            } else {
              _failedEpoch = epoch;
              _failedResult = result;
            }
          } else {
            _failedEpoch = epoch;
            _failedResult = result;
          }
          return result;
        })
        .whenComplete(() {
          if (identical(_flight, future)) _flight = null;
        });
  }
}

final class PublicLeagueCompetition {
  const PublicLeagueCompetition({
    required this.weekStart,
    required this.state,
    this.weeklyScore,
    this.leagueRank,
    this.summitRank,
  });

  final String weekStart;
  final String state;
  final int? weeklyScore;
  final int? leagueRank;
  final int? summitRank;
}

PublicLeagueCompetition? parsePublicLeagueCompetition(Object? raw) {
  if (raw is! Map) return null;
  final weekStart = raw['weekStart']?.toString() ?? '';
  final state = raw['state']?.toString() ?? '';
  if (weekStart.isEmpty || state.isEmpty) return null;
  int? asInt(Object? value) => value is num ? value.toInt() : null;
  return PublicLeagueCompetition(
    weekStart: weekStart,
    state: state,
    weeklyScore: asInt(raw['weeklyScore']),
    leagueRank: asInt(raw['leagueRank']),
    summitRank: asInt(raw['summitRank']),
  );
}

final class PublicPlayerProfile {
  const PublicPlayerProfile({
    required this.publicId,
    required this.nickname,
    required this.showcase,
    required this.tournamentRecords,
    this.providerPhotoUrl,
    this.progression,
    this.leagueId,
    this.leagueDivision = 0,
    this.competition,
  });

  final String publicId;
  final String nickname;
  final String? providerPhotoUrl;
  final List<PublicShowcaseBadge> showcase;
  final List<PublicTournamentRecord> tournamentRecords;
  final PublicProgression? progression;
  final String? leagueId;
  final int leagueDivision;
  final PublicLeagueCompetition? competition;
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
        slot: entry['slot'] is num
            ? (entry['slot'] as num).toInt()
            : items.length + 1,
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

PublicProgression? parsePublicProgression(Object? raw) {
  if (raw is! Map) return null;
  final level = _safePositiveInt(raw['level']);
  final tier = ProfileFrameTier.tryParse(raw['frameTier']?.toString());
  if (level == null || tier == null) return null;
  if (ProgressionMath.frameTierForLevel(level) != tier) return null;
  return PublicProgression(level: level, frameTier: tier);
}

/// Canonical starting progression (Level 1 / 0 XP / revision 0).
///
/// Matches backend PR #97 `initialPrivateProgressionProjection` and the
/// progression-001.v1 zero-XP contract. Never invents XP economics.
PrivateProgression initialPrivateProgressionProjection() {
  final snap = ProgressionMath.snapshotForXp(0);
  return PrivateProgression(
    level: snap.level,
    frameTier: snap.frameTier,
    totalXP: snap.totalXp,
    xpIntoLevel: snap.xpIntoLevel,
    xpRequiredForNextLevel: snap.levelCost,
    ruleVersion: ProgressionRule.version,
    revision: 0,
  );
}

/// Resolves own-profile progression from a parent JSON object field.
///
/// Distinguishes:
/// - key **absent** → unavailable (flag OFF / schema missing) → null, no UI
/// - key present + **JSON null** → staging no-row wire (pre-PR97) → Level 1
/// - key present + object → parse; reject malformed (null, no fabricate)
PrivateProgression? resolvePrivateProgressionField({
  required bool present,
  Object? raw,
}) {
  if (!present) return null;
  if (raw == null) return initialPrivateProgressionProjection();
  return parsePrivateProgression(raw);
}

/// Public profile field resolution — same absent vs null distinction.
PublicProgression? resolvePublicProgressionField({
  required bool present,
  Object? raw,
}) {
  if (!present) return null;
  if (raw == null) {
    final initial = initialPrivateProgressionProjection();
    return PublicProgression(
      level: initial.level,
      frameTier: initial.frameTier,
    );
  }
  return parsePublicProgression(raw);
}

PrivateProgression? parsePrivateProgression(Object? raw) {
  if (raw is! Map) return null;
  final level = _safePositiveInt(raw['level']);
  final tier = ProfileFrameTier.tryParse(raw['frameTier']?.toString());
  final totalXP = _safeNonNegInt(raw['totalXP'] ?? raw['totalXp']);
  final xpInto = _safeNonNegInt(raw['xpIntoLevel']);
  final xpNext = _safePositiveInt(raw['xpRequiredForNextLevel']);
  final ruleVersion = raw['ruleVersion']?.toString() ?? '';
  // revision=0 is the server-authoritative initial (no-row) contract; awards stay >= 1.
  final revision = _safeNonNegInt(raw['revision']);
  if (level == null ||
      tier == null ||
      totalXP == null ||
      xpInto == null ||
      xpNext == null ||
      ruleVersion.isEmpty ||
      revision == null) {
    return null;
  }
  if (revision == 0) {
    if (totalXP != 0 || level != 1 || xpInto != 0) return null;
  } else if (revision < 1) {
    return null;
  }
  if (ProgressionMath.frameTierForLevel(level) != tier) return null;
  final snap = ProgressionMath.snapshotForXp(totalXP);
  if (snap.level != level ||
      snap.xpIntoLevel != xpInto ||
      snap.levelCost != xpNext) {
    return null;
  }
  return PrivateProgression(
    level: level,
    frameTier: tier,
    totalXP: totalXP,
    xpIntoLevel: xpInto,
    xpRequiredForNextLevel: xpNext,
    ruleVersion: ruleVersion,
    revision: revision,
  );
}

int? _safePositiveInt(Object? raw) {
  final n = _safeNonNegInt(raw);
  if (n == null || n < 1) return null;
  return n;
}

int? _safeNonNegInt(Object? raw) {
  if (raw is! num || raw.isNaN || raw.isInfinite) return null;
  final asInt = raw.toInt();
  if (asInt != raw) return null;
  if (asInt < 0 || asInt > 1 << 53) return null;
  return asInt;
}

OwnPublicSettings? parseOwnPublicSettings(
  Object? json, {
  bool? progressionEnabled,
}) {
  if (json is! Map) return null;
  final publicId = json['publicId']?.toString() ?? '';
  final nickname = json['nickname']?.toString() ?? '';
  final revision = json['profileRevision'];
  if (publicId.isEmpty || nickname.isEmpty || revision is! num) return null;
  final photo = json['providerPhotoUrl']?.toString();
  return OwnPublicSettings(
    publicId: publicId,
    nickname: nickname,
    profileRevision: revision.toInt(),
    showcase: _showcase(json['showcase']),
    tournamentRecords: json['tournamentRecordsVisible'] == true
        ? _records(json['tournamentRecords'])
        : const [],
    tournamentRecordsVisible: json['tournamentRecordsVisible'] == true,
    visibilityTermsAccepted: json['visibilityTermsAccepted'] == true,
    visibilityTermsApproved: json['visibilityTermsApproved'] == true,
    providerPhotoUrl: (photo != null && photo.startsWith('https://'))
        ? photo
        : null,
    blockedPublicIds: [
      for (final item
          in json['blockedPublicIds'] is List
              ? json['blockedPublicIds'] as List
              : const [])
        if (item != null) item.toString(),
    ],
    progression: (progressionEnabled ?? playerProgressionFeatureEnabled())
        ? resolvePrivateProgressionField(
            present: json.containsKey('progression'),
            raw: json['progression'],
          )
        : null,
    leagueId: json['league'] is Map
        ? (json['league'] as Map)['leagueId']?.toString()
        : null,
    leagueDivision: json['league'] is Map
        ? ((json['league'] as Map)['division'] as num?)?.toInt() ?? 0
        : 0,
  );
}

/// Leaderboard identity row may expose `progression` or top-level level/frame.
PublicProgression? parseRowProgression(Map<dynamic, dynamic> row) {
  if (row['progression'] is Map) {
    final nested = parsePublicProgression(row['progression']);
    if (nested != null) return nested;
  }
  final level = row['level'];
  final tier = ProfileFrameTier.tryParse(row['frameTier']?.toString());
  if (level is num && tier != null && level.toInt() >= 1) {
    return PublicProgression(level: level.toInt(), frameTier: tier);
  }
  return null;
}

PublicPlayerProfile? parsePublicPlayerProfile(Object? json) {
  if (json is! Map) return null;
  final publicId = json['publicId']?.toString() ?? '';
  final nickname = json['nickname']?.toString() ?? '';
  if (publicId.isEmpty || nickname.isEmpty) return null;
  final photo = json['providerPhotoUrl']?.toString();
  return PublicPlayerProfile(
    publicId: publicId,
    nickname: nickname,
    providerPhotoUrl: (photo != null && photo.startsWith('https://'))
        ? photo
        : null,
    showcase: _showcase(json['showcase']),
    tournamentRecords: _records(json['tournamentRecords']),
    progression: playerProgressionFeatureEnabled()
        ? resolvePublicProgressionField(
            present: json.containsKey('progression'),
            raw: json['progression'],
          )
        : null,
    leagueId: json['league'] is Map
        ? (json['league'] as Map)['leagueId']?.toString()
        : null,
    leagueDivision: json['league'] is Map
        ? ((json['league'] as Map)['division'] as num?)?.toInt() ?? 0
        : 0,
    competition: parsePublicLeagueCompetition(json['competition']),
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
}

