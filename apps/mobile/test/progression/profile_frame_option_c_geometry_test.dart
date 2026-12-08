import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/presentation/level_frame_artwork.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

PrivateProgression _privateLegendary() {
  const level = 140;
  final threshold = ProgressionMath.thresholdXp(level);
  final next = ProgressionMath.thresholdXp(level + 1);
  final into = ((next - threshold) * 0.45).round();
  return PrivateProgression(
    level: level,
    frameTier: ProfileFrameTier.legendary,
    totalXP: threshold + into,
    xpIntoLevel: into,
    xpRequiredForNextLevel: next - threshold,
    ruleVersion: 'progression-001.v1',
    revision: level,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Option C constants: 253 outer/paint, 104 photo; compact 36', () {
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.profilePaintSize, 253);
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactOuterSize, 36);
    expect(ProfileFrame.compactPaintSize, 36);
    expect(
      ProfileFrame.profileOuterSize,
      LevelFrameAssetCatalog.profileArtworkSquareFor104,
    );
  });

  test('every tier measured aperture at 253 is >= 104', () {
    for (final tier in ProfileFrameTier.values) {
      final spec = LevelFrameAssetCatalog.specForTier(tier);
      final aperture = LevelFrameAssetCatalog.photoSizeForFrame(spec, 253);
      expect(
        aperture,
        greaterThanOrEqualTo(104),
        reason: '${tier.wire}: $aperture < 104',
      );
    }
  });

  testWidgets('ProfileFrame profile is 253 and photoSize clamps to 104',
      (tester) async {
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
      expect(tester.getSize(find.byType(ProfileFrame)).width, 253);
      expect(tester.getSize(find.byType(ProfileFrame)).height, 253);
      expect(find.byType(LevelFrameArtwork), findsOneWidget);
      final art =
          tester.widget<LevelFrameArtwork>(find.byType(LevelFrameArtwork));
      expect(art.frameSize, 253);
      expect(art.photoSize, 104);
      // Photo well alignment: ClipOval well must be exactly 104×104 inside 253.
      final wells = find.descendant(
        of: find.byType(LevelFrameArtwork),
        matching: find.byWidgetPredicate(
          (w) =>
              w is SizedBox &&
              w.width == 104 &&
              w.height == 104 &&
              w.child is ClipOval,
        ),
      );
      expect(wells, findsOneWidget);
      final wellCenter = tester.getCenter(wells);
      final frameCenter = tester.getCenter(find.byType(ProfileFrame));
      expect(wellCenter.dx, closeTo(frameCenter.dx, 0.5));
      expect(wellCenter.dy, closeTo(frameCenter.dy, 0.5));
      expect(find.byType(Image), findsWidgets);
    }
  });

  testWidgets('compact ProfileFrame stays 36', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ProfileFrame(
              photoUrl: null,
              semanticLabel: 'c',
              frameTier: ProfileFrameTier.gold,
              layout: ProfileFrameLayout.compact,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ProfileFrame)).width, 36);
  });

  testWidgets(
    'Own / Public / Preview heroes share the same Option C ProfileFrame geometry',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final private = _privateLegendary();
      final public = PublicProgression(
        level: 140,
        frameTier: ProfileFrameTier.legendary,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: GameTokens.bgDeep,
          ),
          home: TournamentLocale(
            locale: const Locale('en'),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    ProfileHero(
                      nickname: 'OwnNick',
                      photoUrl: null,
                      showcase: const [],
                      verified: true,
                      progressionEnabled: true,
                      privateProgression: private,
                    ),
                    ProfileHero(
                      nickname: 'PublicNick',
                      photoUrl: null,
                      showcase: const [],
                      verified: true,
                      progressionEnabled: true,
                      publicProgression: public,
                    ),
                    ProfileHero(
                      nickname: 'PreviewNick',
                      photoUrl: null,
                      showcase: const [],
                      verified: true,
                      progressionEnabled: true,
                      publicProgression: public,
                      onPreview: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final frames = find.byType(ProfileFrame);
      expect(frames, findsNWidgets(3));
      for (final element in frames.evaluate()) {
        final size = tester.getSize(find.byWidget(element.widget));
        expect(size.width, 253);
        expect(size.height, 253);
      }
      final arts = find.byType(LevelFrameArtwork);
      expect(arts, findsNWidgets(3));
      for (final element in arts.evaluate()) {
        final art = element.widget as LevelFrameArtwork;
        expect(art.frameSize, 253);
        expect(art.photoSize, 104);
      }
      expect(find.text('OwnNick'), findsOneWidget);
      expect(find.text('PublicNick'), findsOneWidget);
      expect(find.text('PreviewNick'), findsOneWidget);
      expect(find.byKey(const Key('profile-public-preview')), findsOneWidget);
    },
  );
}
