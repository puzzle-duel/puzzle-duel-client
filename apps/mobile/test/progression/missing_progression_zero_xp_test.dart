import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('zero-XP vs missing progression', () {
    test('absent progression key stays unavailable (no fabricate)', () {
      expect(
        resolvePrivateProgressionField(present: false, raw: null),
        isNull,
      );
      expect(
        resolvePublicProgressionField(present: false, raw: null),
        isNull,
      );
    });

    test('explicit JSON null maps to canonical Level 1 / 0 XP', () {
      final own = resolvePrivateProgressionField(present: true, raw: null);
      expect(own, isNotNull);
      expect(own!.level, ProgressionRule.startingLevel);
      expect(own.totalXP, 0);
      expect(own.xpIntoLevel, 0);
      expect(own.xpRequiredForNextLevel, ProgressionRule.baseLevelCost);
      expect(own.frameTier, ProfileFrameTier.neutral);
      expect(own.revision, 0);
      expect(own.ruleVersion, ProgressionRule.version);

      final pub = resolvePublicProgressionField(present: true, raw: null);
      expect(pub, isNotNull);
      expect(pub!.level, 1);
      expect(pub.frameTier, ProfileFrameTier.neutral);
    });

    test('malformed object remains unavailable (no fabricate)', () {
      expect(
        resolvePrivateProgressionField(
          present: true,
          raw: {'level': 2, 'frameTier': 'neutral'},
        ),
        isNull,
      );
    });

    test('revision=0 wire still parses as Level 1', () {
      final parsed = parsePrivateProgression({
        'level': 1,
        'frameTier': 'neutral',
        'totalXP': 0,
        'xpIntoLevel': 0,
        'xpRequiredForNextLevel': 100,
        'ruleVersion': ProgressionRule.version,
        'revision': 0,
      });
      expect(parsed?.level, 1);
      expect(parsed?.revision, 0);
    });

    testWidgets('ProfileHero shows Level 1 for resolved zero-XP', (tester) async {
      final initial = resolvePrivateProgressionField(present: true, raw: null)!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileHero(
              nickname: 'Ada',
              photoUrl: null,
              showcase: const [],
              verified: true,
              progressionEnabled: true,
              privateProgression: initial,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfileFrame), findsOneWidget);
      expect(find.byType(ProfileLevelChip), findsOneWidget);
      expect(find.byKey(const Key('profile-level-chip-1')), findsOneWidget);
      expect(find.byKey(const Key('profile-hero-xp-progress')), findsOneWidget);
    });

    testWidgets('ProfileHero hides level when progression unavailable',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProfileHero(
              nickname: 'Ada',
              photoUrl: null,
              showcase: [],
              verified: true,
              progressionEnabled: true,
              privateProgression: null,
              publicProgression: null,
            ),
          ),
        ),
      );
      expect(find.byType(ProfileLevelChip), findsNothing);
      expect(find.byType(ProfileFrame), findsNothing);
      expect(find.byType(ProfileNeutralPhotoFrame), findsOneWidget);
    });
  });
}
