import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/level_frame_studio.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpStudio(
    WidgetTester tester, {
    Brightness brightness = Brightness.dark,
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: TournamentLocale(
          locale: locale,
          child: const LevelFrameStudioScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Studio compares production vs premium at locked footprints',
      (tester) async {
    await pumpStudio(tester);

    expect(find.byKey(const Key('level-frame-studio-scaffold')), findsOneWidget);
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.compactPhotoSize, 28);
    expect(ProfileFrame.compactOuterSize, 36);

    // Focus card shows production + premium candidate for default legendary.
    expect(find.byKey(const Key('studio-focus-legendary')), findsOneWidget);
    expect(find.byKey(const Key('studio-prod-profile-legendary')), findsOneWidget);
    expect(find.byKey(const Key('studio-premium-profile-legendary')), findsOneWidget);
    expect(find.byKey(const Key('studio-prod-compact-legendary')), findsOneWidget);
    expect(find.byKey(const Key('studio-premium-compact-legendary')), findsOneWidget);

    // Tier chips are always in the focus wrap (above the fold).
    for (final tier in ProfileFrameTier.values) {
      expect(find.byKey(Key('studio-tier-${tier.wire}')), findsOneWidget);
    }

    // All-tier rows are in a ListView — scroll each into view.
    for (final tier in ProfileFrameTier.values) {
      final row = find.byKey(Key('studio-row-${tier.wire}'));
      await tester.scrollUntilVisible(row, 240);
      expect(row, findsOneWidget);
    }

    // Production Artwork V2 ProfileFrame still present (not replaced by premium).
    expect(find.byType(ProfileFrame), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const Key('studio-focus-legendary')),
      -240,
    );
    expect(find.byKey(const Key('studio-premium-profile-legendary')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('studio-artwork-v2-surface-qa-legendary')),
      240,
    );
    expect(
      find.byKey(const Key('studio-artwork-v2-surface-qa-legendary')),
      findsOneWidget,
    );
  });

  testWidgets('Studio light/dark and reduced-motion controls work', (tester) async {
    await pumpStudio(tester, brightness: Brightness.dark);

    await tester.tap(find.byKey(const Key('studio-brightness-light')));
    await tester.pumpAndSettle();
    final lightScaffold = tester.widget<Scaffold>(
      find.byKey(const Key('level-frame-studio-scaffold')),
    );
    // Studio shell is transparent so shared ArcadeBackdrop celestial shows through.
    expect(lightScaffold.backgroundColor, Colors.transparent);
    expect(find.byKey(const Key('app-celestial-clouds')), findsWidgets);

    await tester.tap(find.byKey(const Key('studio-brightness-dark')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app-celestial-clouds')), findsWidgets);

    final reduce = find.byKey(const Key('studio-reduce-motion'));
    await tester.ensureVisible(reduce);
    await tester.tap(reduce);
    await tester.pumpAndSettle();
    final disable = MediaQuery.of(
      tester.element(find.byKey(const Key('level-frame-studio-scaffold'))),
    ).disableAnimations;
    expect(disable, isTrue);

    await tester.ensureVisible(find.byKey(const Key('studio-tier-infinity')));
    await tester.tap(find.byKey(const Key('studio-tier-infinity')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('studio-focus-infinity')), findsOneWidget);
    expect(find.byKey(const Key('studio-premium-profile-infinity')), findsOneWidget);
  });

  testWidgets('Studio TR copy remains present for Option A labels', (tester) async {
    await pumpStudio(tester, locale: const Locale('tr'));
    expect(find.textContaining('253'), findsWidgets);
    expect(find.textContaining('104'), findsWidgets);
  });

  testWidgets('All-tier Studio comparisons fit narrow device widths',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [320.0, 360.0, 375.0, 402.0]) {
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      await pumpStudio(tester);

      for (final tier in ProfileFrameTier.values) {
        final row = find.byKey(Key('studio-row-${tier.wire}'));
        await tester.scrollUntilVisible(row, 220);
        await tester.pumpAndSettle();
        expect(row, findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Studio overflow at width=$width tier=${tier.wire}',
        );
      }
    }
  });

}
