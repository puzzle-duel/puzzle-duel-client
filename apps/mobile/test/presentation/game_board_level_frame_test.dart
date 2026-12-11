import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/accessible_board.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/theme/app_theme.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ten tiers map onto the approved frame files', () {
    expect(ProfileFrameTier.values, hasLength(10));
    for (final tier in ProfileFrameTier.values) {
      expect(
        GameBoardLevelFrameCatalog.assetPath(tier),
        'assets/game_board_frames/${tier.wire}.png',
      );
      expect(
        File('assets/game_board_frames/${tier.wire}.png').existsSync(),
        isTrue,
      );
      expect(
        File('assets/game_board_frames/2.0x/${tier.wire}.png').existsSync(),
        isTrue,
      );
      expect(
        File('assets/game_board_frames/3.0x/${tier.wire}.png').existsSync(),
        isTrue,
      );
    }
    expect(Directory('assets/level_frames').existsSync(), isTrue);
  });

  test('frame fallback stays neutral without a matching account cache', () {
    expect(
      resolvePracticeBoardFrame(
        verified: false,
        progressionEnabled: true,
        cacheMatchesAccount: true,
        tier: ProfileFrameTier.diamond,
      ),
      ProfileFrameTier.neutral,
    );
    expect(
      resolvePracticeBoardFrame(
        verified: true,
        progressionEnabled: false,
        cacheMatchesAccount: true,
        tier: ProfileFrameTier.gold,
      ),
      ProfileFrameTier.neutral,
    );
    expect(
      resolvePracticeBoardFrame(
        verified: true,
        progressionEnabled: true,
        cacheMatchesAccount: false,
        tier: ProfileFrameTier.infinity,
      ),
      ProfileFrameTier.neutral,
    );
    expect(
      resolvePracticeBoardFrame(
        verified: true,
        progressionEnabled: true,
        cacheMatchesAccount: true,
        tier: null,
      ),
      ProfileFrameTier.neutral,
    );
    expect(
      resolvePracticeBoardFrame(
        verified: true,
        progressionEnabled: true,
        cacheMatchesAccount: true,
        tier: ProfileFrameTier.neutral,
      ),
      ProfileFrameTier.neutral,
    );
    expect(
      resolvePracticeBoardFrame(
        verified: true,
        progressionEnabled: true,
        cacheMatchesAccount: true,
        tier: ProfileFrameTier.legendary,
      ),
      ProfileFrameTier.legendary,
    );
  });

  test('painted rail stays outside the grid on every practice viewport', () {
    const gridChrome = 1.4 + 8;
    for (final viewport in const [
      Size(320, 568),
      Size(390, 844),
      Size(430, 932),
      Size(768, 1024),
      Size(1024, 768),
    ]) {
      final side = _boardSide(viewport);
      final rail = GameBoardLevelFrameCatalog.paintedRailInset(side);
      final overlay = GameBoardLevelFrameCatalog.overlaySide(side);
      expect(overlay / side, closeTo(1024 / 976, 0.0001));
      expect(rail, greaterThan(0));
      expect(rail, lessThan(gridChrome));
      expect(overlay, greaterThan(side));
    }
  });

  testWidgets('the level frame does not change the playable grid', (
    tester,
  ) async {
    const viewport = Size(390, 844);
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final before = _session(5);
    await tester.pumpWidget(_boardHost(before, frame: null));
    await tester.pump();
    final beforeBoard = tester.getSize(find.byKey(const Key('play-board')));
    final beforeCell = tester.getSize(
      find.byKey(const ValueKey('board-ink-0-0')),
    );

    for (final tier in ProfileFrameTier.values) {
      final session = _session(5);
      await tester.pumpWidget(_boardHost(session, frame: tier));
      await tester.pump();
      expect(tester.getSize(find.byKey(const Key('play-board'))), beforeBoard);
      expect(
        tester.getSize(find.byKey(const ValueKey('board-ink-0-0'))),
        beforeCell,
      );
      expect(beforeCell.width, closeTo(beforeCell.height, 0.5));
      final names = tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => (image.image as AssetImage).assetName);
      expect(names, contains(GameBoardLevelFrameCatalog.assetPath(tier)));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('writes level-frame practice evidence', (tester) async {
    const out = '../../../../docs/design/game_board/level_frames';
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final context = tester.element(find.byType(SizedBox));
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage(ArcadeBackdrop.cloudAssetPath),
        context,
      );
      for (final tier in ProfileFrameTier.values) {
        await precacheImage(
          AssetImage(GameBoardLevelFrameCatalog.assetPath(tier)),
          context,
        );
      }
    });
    Future<void> shoot(String name, Widget child, Size viewport) async {
      await tester.binding.setSurfaceSize(viewport);
      await tester.pumpWidget(child);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await expectLater(
        find.byType(RepaintBoundary).first,
        matchesGoldenFile('$out/$name.png'),
      );
    }

    await shoot(
      'neutral_5x5',
      _play(5, ProfileFrameTier.neutral, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'silver_6x6',
      _play(6, ProfileFrameTier.silver, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'diamond_7x7',
      _play(7, ProfileFrameTier.diamond, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'legendary_7x7',
      _play(7, ProfileFrameTier.legendary, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'infinity_7x7',
      _play(7, ProfileFrameTier.infinity, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'infinity_7x7_light',
      _play(7, ProfileFrameTier.infinity, Brightness.light),
      const Size(390, 844),
    );
    await shoot(
      'before_border',
      _play(5, null, Brightness.dark),
      const Size(390, 844),
    );
    await shoot('contact_sheet', _contact(), const Size(900, 420));
    await shoot('tray_closeup', _trayCloseup(), const Size(390, 220));
    await shoot(
      'tournament_e1_neutral',
      _rankedPlay(5, ProfileFrameTier.neutral, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'tournament_m1_gold',
      _rankedPlay(6, ProfileFrameTier.gold, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'tournament_h1_diamond',
      _rankedPlay(7, ProfileFrameTier.diamond, Brightness.dark),
      const Size(390, 844),
    );
    await shoot(
      'tournament_infinity_light',
      _rankedPlay(7, ProfileFrameTier.infinity, Brightness.light),
      const Size(390, 844),
    );
    await shoot(
      'tournament_landscape',
      _rankedPlay(7, ProfileFrameTier.infinity, Brightness.dark),
      const Size(1024, 768),
    );
    await shoot(
      'practice_tournament_side_by_side',
      _sideBySide(),
      const Size(900, 844),
    );
    await shoot('legal_corner_closeup', _cornerCloseup(), const Size(280, 280));
    await tester.binding.setSurfaceSize(null);
  }, skip: Platform.environment['PZD_WRITE_BOARD_PREVIEWS'] != '1');
}

double _boardSide(Size viewport) {
  const header = 52.0 + 28.0 + 36.0;
  const tray = 152.0;
  const pad = 16.0;
  final width = viewport.width - pad;
  final height = viewport.height - header - tray - pad;
  return width < height ? width : height;
}

GameSession _session(int boardSize) {
  final profile = switch (boardSize) {
    6 => DifficultyProfile.medium,
    7 => DifficultyProfile.hard,
    _ => DifficultyProfile.easy,
  };
  return GameSession()
    ..startRound(profile: profile, seed: 64)
    ..selectOffer(0);
}

Widget _boardHost(GameSession session, {required ProfileFrameTier? frame}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          key: const Key('play-board'),
          width: 300,
          height: 300,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AccessibleBoard(
                session: session,
                view: session.view,
                hideBlockedMark: true,
                cornerLegalPreview: true,
                decorativeBorder: frame == null,
              ),
              if (frame != null)
                Positioned(
                  left:
                      -(GameBoardLevelFrameCatalog.overlaySide(300) - 300) / 2,
                  top: -(GameBoardLevelFrameCatalog.overlaySide(300) - 300) / 2,
                  width: GameBoardLevelFrameCatalog.overlaySide(300),
                  height: GameBoardLevelFrameCatalog.overlaySide(300),
                  child: GameBoardLevelFrame(tier: frame),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _play(int boardSize, ProfileFrameTier? tier, Brightness brightness) {
  final session = _session(boardSize);
  final state = session.view.canonicalState!;
  final theme = brightness == Brightness.dark
      ? PuzzleDuelTheme.dark()
      : ThemeData(brightness: Brightness.light);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        child: ArcadeBackdrop(
          child: Column(
            children: [
              const SizedBox(height: 52),
              const SizedBox(height: 28),
              const SizedBox(height: 36),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = constraints.biggest.shortestSide;
                      final overlay = GameBoardLevelFrameCatalog.overlaySide(
                        side,
                      );
                      final outset = (overlay - side) / 2;
                      return Center(
                        child: SizedBox(
                          width: side,
                          height: side,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              AccessibleBoard(
                                session: session,
                                view: session.view,
                                showPlacementPreview: true,
                                hideBlockedMark: true,
                                cornerLegalPreview: true,
                                decorativeBorder: tier == null,
                              ),
                              if (tier != null)
                                Positioned(
                                  left: -outset,
                                  top: -outset,
                                  width: overlay,
                                  height: overlay,
                                  child: GameBoardLevelFrame(tier: tier),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              SizedBox(
                height: 152,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: OfferTray(
                    offers: state.offers,
                    selectedIndex: 0,
                    enabled: true,
                    selectionLabel: 'Select',
                    translucentChrome: true,
                    onSelect: (_) {},
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _contact() {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      backgroundColor: const Color(0xFF070B14),
      body: RepaintBoundary(
        child: GridView.count(
          crossAxisCount: 5,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final tier in ProfileFrameTier.values)
              Padding(
                padding: const EdgeInsets.all(6),
                child: GameBoardLevelFrame(tier: tier),
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _trayCloseup() {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        child: ArcadeBackdrop(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: 152,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: OfferTray(
                  offers: const [OfferEmpty(), OfferEmpty(), OfferEmpty()],
                  selectedIndex: 0,
                  enabled: true,
                  selectionLabel: 'Select',
                  translucentChrome: true,
                  onSelect: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _cornerCloseup() {
  return const RepaintBoundary(
    child: ColoredBox(
      color: Color(0xFF070B14),
      child: Center(
        child: SizedBox(
          width: 220,
          height: 220,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFF18253D),
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
            child: LegalCornerTarget(),
          ),
        ),
      ),
    ),
  );
}

Widget _rankedPlay(
  int boardSize,
  ProfileFrameTier tier,
  Brightness brightness,
) {
  final session = _session(boardSize)..selectOffer(0);
  final state = session.view.canonicalState!;
  final label = switch (boardSize) {
    6 => 'M1',
    7 => 'H1',
    _ => 'E1',
  };
  final theme = brightness == Brightness.dark
      ? PuzzleDuelTheme.dark()
      : ThemeData(brightness: Brightness.light);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        child: ArcadeBackdrop(
          child: Column(
            children: [
              SizedBox(height: 52, child: Text(label)),
              const SizedBox(height: 40, child: Text('Idle 4:30')),
              const SizedBox(height: 48, child: Text('Clear lines')),
              const SizedBox(height: 44),
              Expanded(
                child: CelestialPlayBoard(session: session, tier: tier),
              ),
              SizedBox(
                height: 152,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: OfferTray(
                    offers: state.offers,
                    selectedIndex: 0,
                    enabled: true,
                    selectionLabel: 'Select',
                    translucentChrome: true,
                    onSelect: (_) {},
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _sideBySide() {
  Widget column(String title, int size, ProfileFrameTier tier) {
    final session = _session(size)..selectOffer(0);
    return Expanded(
      child: Column(
        children: [
          SizedBox(height: 28, child: Text(title)),
          Expanded(
            child: CelestialPlayBoard(session: session, tier: tier),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        child: ArcadeBackdrop(
          child: Row(
            children: [
              column('Practice', 5, ProfileFrameTier.silver),
              column('Tournament', 5, ProfileFrameTier.silver),
            ],
          ),
        ),
      ),
    ),
  );
}
