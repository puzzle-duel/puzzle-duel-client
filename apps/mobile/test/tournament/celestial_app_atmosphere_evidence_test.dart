import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_evolution_studio.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/level_frame_studio.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

import '../progression/load_material_fonts.dart';

/// Celestial App Atmosphere visual evidence (Flutter-rendered shells).
///
/// `PZD_FORCE_CELESTIAL_ATMOSPHERE_GOLDENS=1 flutter test \
///   test/tournament/celestial_app_atmosphere_evidence_test.dart --update-goldens`
bool get _force =>
    Platform.environment['PZD_FORCE_CELESTIAL_ATMOSPHERE_GOLDENS'] == '1';

Directory get _goldenDir => Directory(
      '${Directory.current.path}/test/tournament/goldens/celestial_atmosphere');

Directory get _evidenceDir => Directory(
      '${Directory.current.path}/../../docs/design/'
      'player-level-frame-prototypes/pzd-65/celestial-app-atmosphere-evidence');

const _captureKey = Key('celestial-atmosphere-capture');

Widget _shell({
  required Brightness brightness,
  required Widget body,
  String? title,
}) {
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      fontFamily: 'Roboto',
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.transparent,
    ),
    home: TournamentLocale(
      locale: const Locale('en'),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // Capture the full celestial shell (clouds + scrim + chrome).
        body: RepaintBoundary(
          key: _captureKey,
          child: ArcadeBackdrop(
            child: SafeArea(
              child: Column(
                children: [
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          style: TextStyle(
                            color: brightness == Brightness.dark
                                ? GameTokens.textPrimary
                                : const Color(0xFF152038),
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                          ),
                        ),
                      ),
                    ),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _card(String label, Brightness brightness) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: brightness == Brightness.dark
          ? GameTokens.surface
          : Colors.white,
      borderRadius: BorderRadius.circular(GameTokens.radiusMd),
      border: Border.all(color: GameTokens.border),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: brightness == Brightness.dark
            ? GameTokens.textPrimary
            : const Color(0xFF152038),
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

Future<void> _capture(
  WidgetTester tester,
  String name,
) async {
  await expectLater(
    find.byKey(_captureKey),
    matchesGoldenFile('goldens/celestial_atmosphere/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadMaterialFontsForGoldens();
    if (!_force) return;
    if (!_goldenDir.existsSync()) {
      _goldenDir.createSync(recursive: true);
    }
  });

  tearDownAll(() {
    if (!_force || !_goldenDir.existsSync()) return;
    if (!_evidenceDir.existsSync()) {
      _evidenceDir.createSync(recursive: true);
    }
    for (final file in _goldenDir.listSync().whereType<File>()) {
      if (!file.path.endsWith('.png')) continue;
      file.copySync('${_evidenceDir.path}/${file.uri.pathSegments.last}');
    }
  });

  for (final brightness in [Brightness.dark, Brightness.light]) {
    final tag = brightness == Brightness.dark ? 'dark' : 'light';

    testWidgets('home guest shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Puzzle Duel',
          body: ListView(
            padding: const EdgeInsets.only(top: 12),
            children: [
              _card('Guest · Weekly tournament hub', brightness),
              _card('Practice', brightness),
              _card('Leaderboard', brightness),
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('app-celestial-clouds')), findsOneWidget);
      if (_force) await _capture(tester, 'home_guest_$tag');
    });

    testWidgets('home authenticated shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Puzzle Duel',
          body: ListView(
            padding: const EdgeInsets.only(top: 12),
            children: [
              _card('Verified · Selected manifest', brightness),
              _card('Weekly calendar', brightness),
              _card('Leaderboard · Profile', brightness),
            ],
          ),
        ),
      );
      await tester.pump();
      if (_force) await _capture(tester, 'home_auth_$tag');
    });

    testWidgets('own profile guest shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Profile',
          body: ListView(
            children: [
              ProfileHero(
                nickname: 'Guest Player',
                photoUrl: null,
                showcase: const [],
                verified: false,
                progressionEnabled: false,
              ),
              _card('Practice records only', brightness),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-celestial-clouds')), findsOneWidget);
      if (_force) await _capture(tester, 'profile_own_guest_$tag');
    });

    testWidgets('own profile authenticated shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Profile',
          body: ListView(
            children: [
              ProfileHero(
                nickname: 'Ada',
                photoUrl: null,
                showcase: const [],
                verified: true,
                progressionEnabled: true,
                privateProgression: resolvePrivateProgressionField(
                  present: true,
                  raw: null,
                ),
              ),
              _card('Personal records', brightness),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-level-chip-1')), findsOneWidget);
      expect(ProfileFrame.profileOuterSize, 253);
      if (_force) await _capture(tester, 'profile_own_auth_$tag');
    });

    testWidgets('public profile preview shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Preview',
          body: ListView(
            children: [
              ProfileHero(
                nickname: 'Ada',
                photoUrl: null,
                showcase: const [],
                progressionEnabled: true,
                publicProgression: const PublicProgression(
                  level: 20,
                  frameTier: ProfileFrameTier.gold,
                ),
              ),
              _card('Verified tournament records', brightness),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (_force) await _capture(tester, 'profile_public_preview_$tag');
    });

    testWidgets('settings shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Settings',
          body: ListView(
            children: [
              _card('Log Gönder (UAT)', brightness),
              _card('Crash Test (STAGING)', brightness),
              _card('Badge Evolution Studio', brightness),
              _card('Level Frame Studio', brightness),
            ],
          ),
        ),
      );
      await tester.pump();
      if (_force) await _capture(tester, 'settings_$tag');
    });

    testWidgets('leaderboard shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Leaderboard',
          body: ListView(
            children: [
              for (final row in ['#1 Ada · 4800', '#2 Bob · 4200', '#3 Cara · 3900'])
                _card(row, brightness),
            ],
          ),
        ),
      );
      await tester.pump();
      // Leaderboard screen shell uses celestial; compact row frames stay 36.
      expect(ProfileFrame.compactOuterSize, 36);
      if (_force) await _capture(tester, 'leaderboard_$tag');
    });

    testWidgets('practice difficulty shell $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _shell(
          brightness: brightness,
          title: 'Practice',
          body: ListView(
            children: [
              _card('Easy · 5×5', brightness),
              _card('Medium · 6×6', brightness),
              _card('Hard · 7×7', brightness),
            ],
          ),
        ),
      );
      await tester.pump();
      if (_force) await _capture(tester, 'practice_difficulty_$tag');
    });

    testWidgets('level frame studio $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, fontFamily: 'Roboto'),
          home: TournamentLocale(
            locale: const Locale('en'),
            child: const LevelFrameStudioScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-celestial-clouds')), findsWidgets);
      if (_force) {
        await expectLater(
          find.byKey(const Key('level-frame-studio-scaffold')),
          matchesGoldenFile('goldens/celestial_atmosphere/level_frame_studio_$tag.png'),
        );
      }
    });

    testWidgets('badge evolution studio $tag', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, fontFamily: 'Roboto'),
          home: TournamentLocale(
            locale: const Locale('en'),
            child: const BadgeEvolutionStudioScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app-celestial-clouds')), findsOneWidget);
      if (_force) {
        await expectLater(
          find.byKey(const Key('badge-evolution-studio')),
          matchesGoldenFile(
            'goldens/celestial_atmosphere/badge_evolution_studio_$tag.png',
          ),
        );
      }
    });
  }

  testWidgets('gameplay plain backdrop excludes clouds', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ArcadeBackdrop(
          celestial: false,
          child: SizedBox(key: Key('board-shell'), width: 80, height: 80),
        ),
      ),
    );
    expect(find.byKey(const Key('app-celestial-clouds')), findsNothing);
    expect(find.byKey(const Key('board-shell')), findsOneWidget);
  });
}
