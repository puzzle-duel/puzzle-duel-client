// PZD-56 pure milestone math — must match backend `badge-milestones.mts`.

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

final class BadgeSevenDayWindow {
  const BadgeSevenDayWindow({
    required this.startUtcDate,
    required this.endUtcDate,
  });

  final String startUtcDate;
  final String endUtcDate;
}

final class BadgeMilestones {
  const BadgeMilestones._();

  static final _utcDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static const legacyPracticeRules = {
    'core-001.v1',
    'core-001.v2',
    'core-001.v3',
  };
  static const legacyPracticeGenerator = 'gen-001.v1';
  static const celestialPracticeRules =
      'core-001.v2.celestial-flow.candidate.v3';
  static const celestialPracticeGenerator =
      'gen-001.practice.celestial-flow.candidate.v3';

  static const sharedPracticeRules = kSharedPatternCelestialPracticeRules;
  static const sharedPracticeGenerator =
      kSharedPatternCelestialPracticeGenerator;

  static const finalPracticeRules = kFinalPatternCelestialPracticeRules;
  static const finalPracticeGenerator = kFinalPatternCelestialPracticeGenerator;

  static const supportedPracticeRules = {
    'core-001.v1',
    'core-001.v2',
    'core-001.v3',
    celestialPracticeRules,
    sharedPracticeRules,
    finalPracticeRules,
  };
  static const supportedPracticeGenerators = {
    legacyPracticeGenerator,
    celestialPracticeGenerator,
    sharedPracticeGenerator,
    finalPracticeGenerator,
  };

  /// Canonical rules/generator pairs only. Cross-epoch combinations are rejected.
  static bool isSupportedPracticePair(
    String rulesVersion,
    String generatorVersion,
  ) {
    if (legacyPracticeRules.contains(rulesVersion) &&
        generatorVersion == legacyPracticeGenerator) {
      return true;
    }
    return (rulesVersion == celestialPracticeRules &&
            generatorVersion == celestialPracticeGenerator) ||
        (rulesVersion == sharedPracticeRules &&
            generatorVersion == sharedPracticeGenerator) ||
        (rulesVersion == finalPracticeRules &&
            generatorVersion == finalPracticeGenerator);
  }

  static String assertUtcDate(String value) {
    if (!_utcDate.hasMatch(value)) {
      throw FormatException('INVALID_UTC_DATE', value);
    }
    return value;
  }

  static String shiftUtcDate(String utcDate, int deltaDays) {
    assertUtcDate(utcDate);
    final parsed = DateTime.parse('${utcDate}T00:00:00.000Z');
    return parsed
        .add(Duration(days: deltaDays))
        .toIso8601String()
        .substring(0, 10);
  }

  static String utcDayFromEpochMs(int completedAtMs) {
    if (completedAtMs < 0) {
      throw ArgumentError.value(completedAtMs, 'completedAtMs');
    }
    return DateTime.fromMillisecondsSinceEpoch(
      completedAtMs,
      isUtc: true,
    ).toIso8601String().substring(0, 10);
  }

  static int practiceMasterOccurrences(int completedGames) {
    if (completedGames < 0) return 0;
    return completedGames ~/ 10;
  }

  /// Non-overlapping seven-day consecutive windows (for counting only).
  static List<BadgeSevenDayWindow> nonOverlappingSevenDayWindows(
    Iterable<String> distinctActiveUtcDates,
  ) {
    final sorted = distinctActiveUtcDates.map(assertUtcDate).toSet().toList()
      ..sort();
    final windows = <BadgeSevenDayWindow>[];
    var i = 0;
    while (i < sorted.length) {
      var runEnd = i;
      while (runEnd + 1 < sorted.length &&
          shiftUtcDate(sorted[runEnd], 1) == sorted[runEnd + 1]) {
        runEnd += 1;
      }
      final runLength = runEnd - i + 1;
      final completeWindows = runLength ~/ 7;
      for (var w = 0; w < completeWindows; w++) {
        windows.add(
          BadgeSevenDayWindow(
            startUtcDate: sorted[i + w * 7],
            endUtcDate: sorted[i + w * 7 + 6],
          ),
        );
      }
      i = runEnd + 1;
    }
    return windows;
  }

  /// Stable lifetime award count — not window-boundary identities.
  static int totalCompleteSevenDayWindows(
    Iterable<String> distinctActiveUtcDates,
  ) => nonOverlappingSevenDayWindows(distinctActiveUtcDates).length;

  static String loyaltyEvidenceKey(String utcDate) =>
      'loyalty:utc:${assertUtcDate(utcDate)}';

  static String practiceMasterEvidenceKey(int occurrence) {
    if (occurrence < 1) throw ArgumentError.value(occurrence, 'occurrence');
    return 'practice_master:occurrence:$occurrence';
  }

  static String unstoppableOccurrenceEvidenceKey(int occurrence) {
    if (occurrence < 1) throw ArgumentError.value(occurrence, 'occurrence');
    return 'unstoppable:occurrence:$occurrence';
  }

  static bool isUnstoppableOccurrenceKey(String key) =>
      key.startsWith('unstoppable:occurrence:');

  static bool isLegacyUnstoppableWindowKey(String key) =>
      key.startsWith('unstoppable:window:');

  static const practiceBadgeSyncMaxCompletions = 40;
}
