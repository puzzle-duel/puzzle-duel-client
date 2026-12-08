import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';

void main() {
  testWidgets('flag off keeps neutral photo frame', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProfileHero(
            nickname: 'Ada',
            photoUrl: null,
            showcase: [],
            progressionEnabled: false,
            privateProgression: PrivateProgression(
              level: 42,
              frameTier: ProfileFrameTier.gold,
              totalXP: 5000,
              xpIntoLevel: 10,
              xpRequiredForNextLevel: 200,
              ruleVersion: 'progression-001.v1',
              revision: 1,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ProfileNeutralPhotoFrame), findsOneWidget);
    expect(find.byType(ProfileFrame), findsNothing);
    expect(find.byType(ProfileLevelChip), findsNothing);
    expect(find.byKey(const Key('profile-hero-xp-progress')), findsNothing);
  });

  testWidgets('own progression shows frame chip and XP bar', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProfileHero(
            nickname: 'Ada',
            photoUrl: null,
            showcase: [],
            progressionEnabled: true,
            privateProgression: PrivateProgression(
              level: 1000000,
              frameTier: ProfileFrameTier.infinity,
              totalXP: 199997250,
              xpIntoLevel: 50,
              xpRequiredForNextLevel: 200,
              ruleVersion: 'progression-001.v1',
              revision: 3,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ProfileFrame), findsOneWidget);
    expect(find.byKey(const Key('profile-level-chip-1000000')), findsOneWidget);
    expect(find.byKey(const Key('profile-hero-xp-progress')), findsOneWidget);
    expect(find.byKey(const Key('profile-hero-xp-remaining')), findsOneWidget);
  });

  testWidgets('public progression hides XP bar', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProfileHero(
            nickname: 'Bob',
            photoUrl: null,
            showcase: [],
            progressionEnabled: true,
            publicProgression: PublicProgression(
              level: 20,
              frameTier: ProfileFrameTier.gold,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ProfileFrame), findsOneWidget);
    expect(find.byKey(const Key('profile-level-chip-20')), findsOneWidget);
    expect(find.byKey(const Key('profile-hero-xp-progress')), findsNothing);
  });
}