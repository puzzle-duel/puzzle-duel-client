import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('initial progression revision=0 contract', () {
    test('parser accepts server no-row Level 1 / 0 XP / revision 0', () {
      final parsed = parsePrivateProgression({
        'level': 1,
        'frameTier': 'neutral',
        'totalXP': 0,
        'xpIntoLevel': 0,
        'xpRequiredForNextLevel': 100,
        'ruleVersion': ProgressionRule.version,
        'revision': 0,
      });
      expect(parsed, isNotNull);
      expect(parsed!.level, 1);
      expect(parsed.totalXP, 0);
      expect(parsed.xpIntoLevel, 0);
      expect(parsed.xpRequiredForNextLevel, 100);
      expect(parsed.frameTier, ProfileFrameTier.neutral);
      expect(parsed.revision, 0);
      expect(
        parsed.xpRequiredForNextLevel - parsed.xpIntoLevel,
        ProgressionRule.xpPerOfficialSeries,
      );
    });

    test('parser rejects revision 0 unless Level 1 / 0 XP', () {
      expect(
        parsePrivateProgression({
          'level': 2,
          'frameTier': 'neutral',
          'totalXP': 100,
          'xpIntoLevel': 0,
          'xpRequiredForNextLevel': 102,
          'ruleVersion': ProgressionRule.version,
          'revision': 0,
        }),
        isNull,
      );
    });

    test('award revisions remain positive and parse', () {
      final snap = ProgressionMath.snapshotForXp(100);
      final parsed = parsePrivateProgression({
        'level': snap.level,
        'frameTier': snap.frameTier.wire,
        'totalXP': snap.totalXp,
        'xpIntoLevel': snap.xpIntoLevel,
        'xpRequiredForNextLevel': snap.levelCost,
        'ruleVersion': ProgressionRule.version,
        'revision': 1,
      });
      expect(parsed, isNotNull);
      expect(parsed!.revision, greaterThanOrEqualTo(1));
    });

    testWidgets('ProfileHero shows Level 1 bar and starter frame for initial',
        (tester) async {
      final initial = parsePrivateProgression({
        'level': 1,
        'frameTier': 'neutral',
        'totalXP': 0,
        'xpIntoLevel': 0,
        'xpRequiredForNextLevel': 100,
        'ruleVersion': ProgressionRule.version,
        'revision': 0,
      })!;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            DefaultMaterialLocalizations.delegate,
            DefaultWidgetsLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: ProfileHero(
                  nickname: 'Ada',
                  photoUrl: null,
                  showcase: const [],
                  verified: true,
                  progressionEnabled: true,
                  privateProgression: initial,
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-hero-xp-progress')), findsOneWidget);
      expect(find.byKey(const Key('profile-hero-xp-remaining')), findsOneWidget);
      expect(find.byKey(const Key('profile-level-chip-1')), findsOneWidget);
      final copy = TournamentCopy.of(
        tester.element(find.byType(ProfileHero)),
      );
      expect(
        find.text(copy.profileXpRemaining(100)),
        findsOneWidget,
      );
      expect(
        find.text(copy.profileFramePrestigeName(ProfileFrameTier.neutral)),
        findsOneWidget,
      );
    });
  });
}
