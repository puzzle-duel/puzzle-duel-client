import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

import 'load_material_fonts.dart';

/// Geometry-gate visual evidence via Flutter golden captures (real widget tree).
///
/// Run:
/// `PZD_FORCE_PROFILE_FRAME_GOLDENS=1 flutter test test/progression/pzd65_geometry_gate_evidence_test.dart --update-goldens`
/// then copy goldens into the docs evidence folder (script below in test tearDownAll).
bool get _force =>
    Platform.environment['PZD_FORCE_PROFILE_FRAME_GOLDENS'] == '1';

Directory get _goldenDir => Directory(
      '${Directory.current.path}/test/progression/goldens/geometry_gate');

Directory get _evidenceDir => Directory(
      '${Directory.current.path}/../../docs/design/'
      'player-level-frame-prototypes/pzd-65/geometry-gate-evidence');

const _captureKey = Key('geometry-gate-capture');

Widget _wrap({
  required Brightness brightness,
  required Widget child,
}) {
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? GameTokens.bgDeep
          : const Color(0xFFF3F5F8),
    ),
    home: TournamentLocale(
      locale: const Locale('en'),
      child: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: _captureKey,
            child: child,
          ),
        ),
      ),
    ),
  );
}

Future<void> _precacheTier(
  WidgetTester tester,
  ProfileFrameTier tier,
) async {
  final element = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    await precacheImage(
      AssetImage(LevelFrameAssetCatalog.assetPathForTier(tier)),
      element,
    );
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadMaterialFontsForGoldens();
    if (!_force) return;
    if (!_goldenDir.existsSync()) {
      _goldenDir.createSync(recursive: true);
    }
    if (!_evidenceDir.existsSync()) {
      _evidenceDir.createSync(recursive: true);
    }
  });

  tearDownAll(() {
    if (!_force) return;
    // Mirror goldens into owner-facing evidence folder.
    if (!_goldenDir.existsSync()) return;
    for (final file in _goldenDir.listSync().whereType<File>()) {
      if (!file.path.endsWith('.png')) continue;
      final name = file.uri.pathSegments.last;
      file.copySync('${_evidenceDir.path}/$name');
    }
    File('${_evidenceDir.path}/README.txt').writeAsStringSync(
      'PZD-65 geometry-gate evidence (Flutter golden widget renders)\n'
      'Profile outer=${ProfileFrame.profileOuterSize} '
      'photo=${ProfileFrame.profilePhotoSize}\n'
      'Compact outer=${ProfileFrame.compactOuterSize} '
      '(layout locked; aperture photo)\n'
      'Source goldens: apps/mobile/test/progression/goldens/geometry_gate/\n'
      'Assets: apps/mobile/assets/level_frames/*.png (unmodified)\n',
    );
  });

  for (final tier in ProfileFrameTier.values) {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      final tag = brightness == Brightness.dark ? 'dark' : 'light';
      testWidgets('profile ${tier.wire} $tag', (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 320));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          _wrap(
            brightness: brightness,
            child: ProfileFrame(
              photoUrl: null,
              semanticLabel: tier.wire,
              frameTier: tier,
              layout: ProfileFrameLayout.profile,
            ),
          ),
        );
        await _precacheTier(tester, tier);
        await tester.pumpAndSettle();
        expect(find.byType(Image), findsWidgets);
        await expectLater(
          find.byKey(_captureKey),
          matchesGoldenFile('goldens/geometry_gate/profile_${tier.wire}_$tag.png'),
          skip: !_force,
        );
      }, skip: !_force);
    }
  }

  testWidgets('leaderboard compact dark', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrap(
        brightness: Brightness.dark,
        child: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final tier in [
                ProfileFrameTier.gold,
                ProfileFrameTier.legendary,
                ProfileFrameTier.infinity,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      ProfileFrame(
                        photoUrl: null,
                        semanticLabel: tier.wire,
                        frameTier: tier,
                        layout: ProfileFrameLayout.compact,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tier.wire,
                          style: const TextStyle(
                            color: GameTokens.textPrimary,
                            fontFamily: 'Roboto',
                          ),
                        ),
                      ),
                      const Text(
                        '9999',
                        style: TextStyle(
                          color: GameTokens.textSecondary,
                          fontFamily: 'Roboto',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(_captureKey),
      matchesGoldenFile('goldens/geometry_gate/leaderboard_compact_dark.png'),
      skip: !_force,
    );
  }, skip: !_force);

  for (final prestige in BadgePrestige.values) {
    testWidgets('badge on_time ${prestige.wire}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(220, 260));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrap(
          brightness: Brightness.dark,
          child: BadgeMedallion(
            badgeId: BadgeId.onTime,
            prestige: prestige,
            earnedCount: 12,
            prestigeLabel: prestige.wire,
            semanticLabel: 'on_time ${prestige.wire}',
            width: 160,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(_captureKey),
        matchesGoldenFile(
          'goldens/geometry_gate/badge_on_time_${prestige.wire}_dark.png',
        ),
        skip: !_force,
      );
    }, skip: !_force);
  }

  testWidgets('profile vs compact legendary', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrap(
        brightness: Brightness.dark,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ProfileFrame(
              photoUrl: null,
              semanticLabel: 'profile',
              frameTier: ProfileFrameTier.legendary,
              layout: ProfileFrameLayout.profile,
            ),
            const SizedBox(width: 24),
            ProfileFrame(
              photoUrl: null,
              semanticLabel: 'compact',
              frameTier: ProfileFrameTier.legendary,
              layout: ProfileFrameLayout.compact,
            ),
          ],
        ),
      ),
    );
    await _precacheTier(tester, ProfileFrameTier.legendary);
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(_captureKey),
      matchesGoldenFile(
        'goldens/geometry_gate/profile_vs_compact_legendary_dark.png',
      ),
      skip: !_force,
    );
  }, skip: !_force);

  for (final brightness in [Brightness.dark, Brightness.light]) {
    final tag = brightness == Brightness.dark ? 'dark' : 'light';
    testWidgets('studio strip 1-5 $tag', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1500, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final tiers = ProfileFrameTier.values.take(5).toList();
      await tester.pumpWidget(
        _wrap(
          brightness: brightness,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final tier in tiers)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ProfileFrame(
                        photoUrl: null,
                        semanticLabel: tier.wire,
                        frameTier: tier,
                        layout: ProfileFrameLayout.profile,
                      ),
                      const SizedBox(height: 6),
                      ProfileFrame(
                        photoUrl: null,
                        semanticLabel: '${tier.wire}-c',
                        frameTier: tier,
                        layout: ProfileFrameLayout.compact,
                      ),
                      Text(tier.wire, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
      for (final tier in tiers) {
        await _precacheTier(tester, tier);
      }
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(_captureKey),
        matchesGoldenFile('goldens/geometry_gate/studio_tiers_1_5_$tag.png'),
        skip: !_force,
      );
    }, skip: !_force);

    testWidgets('studio strip 6-10 $tag', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1500, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final tiers = ProfileFrameTier.values.skip(5).toList();
      await tester.pumpWidget(
        _wrap(
          brightness: brightness,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final tier in tiers)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ProfileFrame(
                        photoUrl: null,
                        semanticLabel: tier.wire,
                        frameTier: tier,
                        layout: ProfileFrameLayout.profile,
                      ),
                      const SizedBox(height: 6),
                      ProfileFrame(
                        photoUrl: null,
                        semanticLabel: '${tier.wire}-c',
                        frameTier: tier,
                        layout: ProfileFrameLayout.compact,
                      ),
                      Text(tier.wire, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
      for (final tier in tiers) {
        await _precacheTier(tester, tier);
      }
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(_captureKey),
        matchesGoldenFile('goldens/geometry_gate/studio_tiers_6_10_$tag.png'),
        skip: !_force,
      );
    }, skip: !_force);
  }
}
