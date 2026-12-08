import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/level_frame_artwork.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ProfileFrame uses PNG artwork for all tiers', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final tier in ProfileFrameTier.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: GameTokens.bgDeep,
            body: Center(
              child: ProfileFrame(
                photoUrl: null,
                semanticLabel: 'photo',
                frameTier: tier,
                layout: ProfileFrameLayout.profile,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LevelFrameArtwork), findsOneWidget);
      expect(
        tester.getSize(find.byType(ProfileFrame)).width,
        ProfileFrame.profileOuterSize,
      );
      expect(find.byType(Image), findsWidgets);
    }
  });

  testWidgets('compact ProfileFrame keeps 36 layout footprint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ProfileFrame(
              photoUrl: null,
              semanticLabel: 'photo',
              frameTier: ProfileFrameTier.gold,
              layout: ProfileFrameLayout.compact,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ProfileFrame)).width, 36);
    expect(find.byType(LevelFrameArtwork), findsOneWidget);
  });

  testWidgets('BadgeMedallion earned prestige uses shared PNG frame', (
    tester,
  ) async {
    for (final prestige in BadgePrestige.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: GameTokens.bgDeep,
            body: Center(
              child: BadgeMedallion(
                badgeId: BadgeId.onTime,
                prestige: prestige,
                earnedCount: 10,
                prestigeLabel: prestige.wire.toUpperCase(),
                semanticLabel: prestige.wire,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsWidgets);
    }
  });

  testWidgets('locked BadgeMedallion has no PNG frame image', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BadgeMedallion(
              badgeId: BadgeId.loyalty,
              prestige: null,
              earnedCount: 0,
              prestigeLabel: '',
              semanticLabel: 'locked',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
  });
}
