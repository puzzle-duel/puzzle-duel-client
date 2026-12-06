import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';

/// Canonical backend ProgressionAwardWire receipt (PZD-63).
///
/// Present only when an official series XP grant succeeded. Pending/duplicate
/// paths omit the HTTP field entirely — never invent a win from partial JSON.
final class ProgressionAwardReceipt {
  const ProgressionAwardReceipt({
    required this.sourceType,
    required this.sourceId,
    required this.xpDelta,
    required this.previousLevel,
    required this.awardedLevel,
    required this.levelsGained,
    required this.awardedTotalXP,
    required this.frameTier,
    required this.revision,
    required this.ruleVersion,
  });

  static const officialSeriesSourceType = 'official_series';

  final String sourceType;
  final String sourceId;
  final int xpDelta;
  final int previousLevel;
  final int awardedLevel;
  final int levelsGained;
  final int awardedTotalXP;
  final ProfileFrameTier frameTier;
  final int revision;
  final String ruleVersion;

  /// Account-agnostic immutable award identity for dedupe keys.
  String get identityKey => '$sourceType|$sourceId|$revision';

  /// Strict parse of backend wire JSON. Returns null on any malformation.
  static ProgressionAwardReceipt? tryParse(Object? raw) {
    if (raw is! Map) return null;
    if (raw['granted'] != true) return null;

    final sourceType = raw['sourceType']?.toString() ?? '';
    final sourceId = raw['sourceId']?.toString() ?? '';
    if (sourceType != officialSeriesSourceType) return null;
    if (!_isCanonicalUuid(sourceId)) return null;

    final xpDelta = _safeNonNegInt(raw['xpDelta']);
    final previousLevel = _safePositiveInt(raw['previousLevel']);
    final awardedLevel = _safePositiveInt(raw['awardedLevel']);
    final levelsGained = _safeNonNegInt(raw['levelsGained']);
    final awardedTotalXP = _safeNonNegInt(raw['awardedTotalXP']);
    final revision = _safePositiveInt(raw['revision']);
    final ruleVersion = raw['ruleVersion']?.toString() ?? '';
    final tier = ProfileFrameTier.tryParse(raw['frameTier']?.toString());

    if (xpDelta == null ||
        xpDelta <= 0 ||
        previousLevel == null ||
        awardedLevel == null ||
        levelsGained == null ||
        awardedTotalXP == null ||
        revision == null ||
        tier == null ||
        ruleVersion.isEmpty) {
      return null;
    }
    if (awardedLevel < previousLevel) return null;
    if (levelsGained != awardedLevel - previousLevel) return null;
    if (ruleVersion != ProgressionRule.version) return null;

    // Frame must match progression-001.v1 for awardedLevel.
    final expectedFrame = ProgressionMath.frameTierForLevel(awardedLevel);
    if (tier != expectedFrame) return null;

    return ProgressionAwardReceipt(
      sourceType: sourceType,
      sourceId: sourceId.toLowerCase(),
      xpDelta: xpDelta,
      previousLevel: previousLevel,
      awardedLevel: awardedLevel,
      levelsGained: levelsGained,
      awardedTotalXP: awardedTotalXP,
      frameTier: tier,
      revision: revision,
      ruleVersion: ruleVersion,
    );
  }

  static final RegExp _uuidRe = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  static bool _isCanonicalUuid(String raw) => _uuidRe.hasMatch(raw.trim());

  static int? _safePositiveInt(Object? raw) {
    final n = _safeNonNegInt(raw);
    if (n == null || n < 1) return null;
    return n;
  }

  static int? _safeNonNegInt(Object? raw) {
    if (raw is! num || raw.isNaN || raw.isInfinite) return null;
    final asInt = raw.toInt();
    if (asInt != raw) return null; // reject non-integers
    if (asInt < 0) return null;
    // Dart int is arbitrary precision; still reject absurd transport values.
    if (asInt > 1 << 53) return null;
    return asInt;
  }
}
