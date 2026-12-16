import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/accessible_board.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/dual_line_led.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/app_theme.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Practice returns to the original square board and three-slot tray.
/// The celestial backdrop and a translucent tray shell are the only
/// additions. The metallic skin is no longer on the runtime path.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('practice play source keeps clouds and drops the metal skin', () {
    final practice = File('lib/tournament/practice_flow.dart')
        .readAsStringSync();
    final tournament = File('lib/tournament/tournament_uat_app.dart')
        .readAsStringSync();
    final backdrop = File('lib/presentation/widgets/arcade_backdrop.dart')
        .readAsStringSync();
    final painter = File('lib/presentation/game/board/puzzle_board_game.dart')
        .readAsStringSync();
    final pubspec = File('pubspec.yaml').readAsStringSync();

    final frame = File(
      'lib/presentation/game/board/game_board_level_frame.dart',
    ).readAsStringSync();
    expect(practice.contains('ArcadeBackdrop'), isTrue);
    expect(practice.contains('CelestialPlayBoard'), isTrue);
    expect(frame.contains('hideBlockedMark: true'), isTrue);
    expect(frame.contains('cornerLegalPreview: cornerLegalPreview'), isTrue);
    expect(frame.contains('decorativeBorder: false'), isTrue);
    expect(practice.contains('0.15'), isFalse);
    expect(practice.contains('translucentChrome: true'), isTrue);
    expect(practice.contains('celestial: false'), isFalse);
    expect(practice.contains('GamePieceTray'), isFalse);
    expect(practice.contains('PracticeGameStage'), isFalse);
    expect(practice.contains('GameBoardSkin'), isFalse);
    expect(backdrop.contains('celestial_clouds.webp'), isTrue);
    expect(backdrop.contains('this.celestial = true'), isTrue);
    expect(painter.contains('paintBlockedMark'), isTrue);
    expect(painter.contains('cell * 0.9'), isTrue);
    expect(painter.contains('drawLine'), isTrue);
    expect(tournament.contains('CelestialPlayBoard'), isTrue);
    expect(tournament.contains('translucentChrome: true'), isTrue);
    expect(tournament.contains('_RankedBoardSlot'), isTrue);
    expect(tournament.contains('celestial_clouds.webp'), isFalse);
    expect(pubspec.contains('game_board/'), isFalse);
    expect(Directory('assets/game_board').existsSync(), isFalse);
  });

  testWidgets('practice tray has no shared chrome and tournament keeps it', (
    tester,
  ) async {
    await tester.pumpWidget(_trayHost(translucent: true));
    final practiceBoxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(OfferTray),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(practiceBoxes, hasLength(3));
    for (final box in practiceBoxes) {
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color!.a, greaterThan(0.5));
    }
    expect(find.byKey(const ValueKey('offer-slot-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('offer-slot-2')), findsOneWidget);

    await tester.pumpWidget(_trayHost(translucent: false));
    final solid = _outerTray(tester);
    expect(solid.color!.a, closeTo(0.92, 0.001));
    expect(solid.border, isNotNull);
    expect(solid.boxShadow, isNotNull);
  });

  for (final boardSize in [5, 6, 7]) {
    for (final viewport in const [
      Size(320, 568),
      Size(390, 844),
      Size(430, 932),
      Size(768, 1024),
      Size(1024, 768),
    ]) {
      testWidgets(
        'original square board ${boardSize}x$boardSize at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (tester) async {
          await tester.binding.setSurfaceSize(viewport);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final session = _session(boardSize);
          await tester.pumpWidget(_stage(session));
          await tester.pump();

          expect(tester.takeException(), isNull);
          final board = tester.getSize(find.byKey(const Key('play-board')));
          expect(board.width, closeTo(board.height, 0.01));
          final expected = _originalSide(viewport);
          expect(board.width, closeTo(expected, 0.5));
          expect(board.width, lessThanOrEqualTo(viewport.shortestSide));

          final cell = tester.getSize(
            find.byKey(const ValueKey('board-ink-0-0')),
          );
          final next = tester.getSize(
            find.byKey(const ValueKey('board-ink-0-1')),
          );
          expect(cell.width, closeTo(cell.height, 0.5));
          expect(next.width, closeTo(cell.width, 0.5));
          expect(next.height, closeTo(cell.height, 0.5));

          final slots = [
            for (var i = 0; i < 3; i++)
              tester.getSize(find.byKey(ValueKey('offer-slot-$i'))),
          ];
          expect(slots[0].width, closeTo(slots[1].width, 0.5));
          expect(slots[1].width, closeTo(slots[2].width, 0.5));
          expect(slots[0].height, closeTo(118, 0.5));
          expect(slots[1].height, closeTo(slots[0].height, 0.5));

          final chrome = tester
              .widgetList<DecoratedBox>(
                find.descendant(
                  of: find.byKey(const Key('play-board')),
                  matching: find.byType(DecoratedBox),
                ),
              )
              .map((box) => box.decoration)
              .whereType<BoxDecoration>()
              .firstWhere((decoration) => decoration.border != null);
          expect((chrome.border! as Border).top.width, 1.4);
        },
      );
    }
  }

  testWidgets('practice legal marks are corners and skip blocked cells', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = _session(5);
    await tester.pumpWidget(_stage(session));
    await tester.pump();

    final state = session.view.canonicalState!;
    expect(state.blocked, isNotEmpty);
    for (final cell in state.blocked) {
      expect(
        find.byKey(ValueKey('board-legal-${cell.row}-${cell.column}')),
        findsNothing,
      );
    }
    final legal = _firstLegal(session);
    expect(legal, isNotNull);
    expect(
      tester.widget(
        find.byKey(ValueKey('board-legal-${legal!.row}-${legal.column}')),
      ),
      isA<DualLineLedSlot>(),
    );

    await tester.pumpWidget(_stage(session, corners: false));
    await tester.pump();
    expect(
      tester.widget(
        find.byKey(ValueKey('board-legal-${legal.row}-${legal.column}')),
      ),
      isA<DecoratedBox>(),
    );
  });

  testWidgets('Celestial legal targets use quiet light without changing legal cells', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = GameSession();
    addTearDown(session.dispose);
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
        practiceCelestialFlow: true,
      ),
      isTrue,
    );
    final state = session.view.canonicalState!;
    for (var offer = 0; offer < state.offers.length; offer++) {
      session.selectOffer(offer);
      await tester.pumpWidget(_stage(session));
      await tester.pump();
      final piece = state.offers[offer].pieceOrNull!;
      var legalCount = 0;
      for (var r = 0; r < state.boardSize; r++) {
        for (var c = 0; c < state.boardSize; c++) {
          final target = find.byKey(ValueKey('board-legal-$r-$c'));
          final legal = canPlaceAt(
            boardSize: state.boardSize,
            cells: state.cells,
            blocked: state.blocked,
            piece: piece,
            tap: Coordinate(row: r, column: c),
          );
          if (legal) {
            legalCount++;
            expect(target, findsOneWidget);
            final layer = tester.widget<DualLineLedLayer>(
              find.byType(DualLineLedLayer),
            );
            expect(layer.color, GameTokens.pieceFill(piece.shape));
          } else {
            expect(target, findsNothing);
          }
        }
      }
      expect(legalCount, greaterThan(0));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('soft square light lowers peak, closes edges and leaves center clear', (
    tester,
  ) async {
    const side = 96;
    Future<({int peak, int center, List<int> edges})> measure(bool glow) async {
      final recorder = ui.PictureRecorder();
      LegalCornerTargetPainter(softGlow: glow).paint(
        Canvas(recorder),
        const Size.square(96),
      );
      final pixels = (await tester.runAsync(() async {
        final image = await recorder.endRecording().toImage(side, side);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data;
      }))!;
      var peak = 0;
      for (var i = 3; i < pixels.lengthInBytes; i += 4) {
        final alpha = pixels.getUint8(i);
        if (alpha > peak) peak = alpha;
      }
      return (
        peak: peak,
        center: pixels.getUint8((48 * side + 48) * 4 + 3),
        edges: [
          for (final (x, y) in [(48, 11), (85, 48), (48, 85), (11, 48)])
            pixels.getUint8((y * side + x) * 4 + 3),
        ],
      );
    }
    final legacy = await measure(false);
    final light = await measure(true);
    expect(light.peak, greaterThan(0));
    expect(light.peak, lessThan(legacy.peak));
    expect(light.center, 0);
    expect(light.edges, everyElement(greaterThan(0)));
    expect(legacy.edges, everyElement(0));
  });

  test('selected stone tint changes repaint even with unchanged geometry', () {
    for (final shape in Shape.values) {
      final painter = LegalCornerTargetPainter(
        softGlow: true,
        glowColor: GameTokens.pieceFill(shape),
      );
      for (final previous in Shape.values) {
        expect(
          painter.shouldRepaint(LegalCornerTargetPainter(
            softGlow: true,
            glowColor: GameTokens.pieceFill(previous),
          )),
          shape != previous,
        );
      }
    }
  });

  testWidgets('corner target leaves the cell center empty', (tester) async {
    const side = 96.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const LegalCornerTargetPainter().paint(canvas, const Size.square(side));
    final bytes = (await tester.runAsync(() async {
      final image = await recorder.endRecording().toImage(
        side.toInt(),
        side.toInt(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data;
    }))!;
    int alphaAt(int x, int y) => bytes.getUint8((y * side.toInt() + x) * 4 + 3);

    expect(alphaAt(48, 48), 0);
    expect(alphaAt(48, 12), 0);
    expect(alphaAt(22, 11), greaterThan(80));
    expect(alphaAt(74, 11), greaterThan(80));
    expect(alphaAt(11, 22), greaterThan(80));
    expect(alphaAt(85, 74), greaterThan(80));

    var ink = 0;
    for (var i = 3; i < bytes.lengthInBytes; i += 4) {
      if (bytes.getUint8(i) > 20) ink++;
    }
    expect(ink, lessThan(side.toInt() * side.toInt() * 0.22));
  });

  testWidgets('a legal tap still places a piece', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = _session(5);
    await tester.pumpWidget(_stage(session));
    await tester.pump();
    final target = _firstLegal(session);
    expect(target, isNotNull);
    await tester.tap(
      find.byKey(ValueKey('board-ink-${target!.row}-${target.column}')),
    );
    await tester.pump();
    expect(session.view.canonicalState!.turnsUsed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('5x5 6x6 7x7 practice goldens', (tester) async {
    final force = Platform.environment['PZD47_FORCE_GOLDENS'] == '1';
    final update = Platform.environment['PZD_UPDATE_BOARD_GOLDENS'] == '1';
    if (!force && !update) {
      // ignore: avoid_print
      print('PZD64_GOLDEN_SKIP');
      return;
    }
    for (final boardSize in [5, 6, 7]) {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      final session = _session(boardSize);
      await _pumpPainted(
        tester,
        RepaintBoundary(
          key: const Key('practice-golden'),
          child: _stage(session),
        ),
      );
      await expectLater(
        find.byKey(const Key('practice-golden')),
        matchesGoldenFile('goldens/practice_play_${boardSize}x$boardSize.png'),
      );
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('writes simplified practice previews', (tester) async {
    if (Platform.environment['PZD_WRITE_BOARD_PREVIEWS'] != '1') {
      // ignore: avoid_print
      print('PZD64_PREVIEW_SKIP');
      return;
    }
    for (final boardSize in [5, 6, 7]) {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      final session = _session(boardSize);
      await _pumpPainted(
        tester,
        RepaintBoundary(
          key: const Key('practice-preview'),
          child: _stage(session),
        ),
      );
      await expectLater(
        find.byKey(const Key('practice-preview')),
        matchesGoldenFile(
          '../../../../docs/design/game_board/practice_original_celestial/'
          'practice_${boardSize}x$boardSize.png',
        ),
      );
    }
    await tester.binding.setSurfaceSize(null);
  }, skip: Platform.environment['PZD_WRITE_BOARD_PREVIEWS'] != '1');
}

BoxDecoration _outerTray(WidgetTester tester) {
  final box = tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(OfferTray),
          matching: find.byType(DecoratedBox),
        ),
      )
      .first;
  return box.decoration as BoxDecoration;
}

Widget _trayHost({required bool translucent}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          height: 152,
          child: OfferTray(
            offers: const [OfferEmpty(), OfferEmpty(), OfferEmpty()],
            selectedIndex: 0,
            enabled: true,
            translucentChrome: translucent,
            onSelect: (_) {},
          ),
        ),
      ),
    ),
  );
}

Widget _stage(GameSession session, {bool corners = true}) {
  final state = session.view.canonicalState!;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: ArcadeBackdrop(
        child: Column(
          children: [
            const SizedBox(height: 52),
            const SizedBox(height: 28),
            const SizedBox(height: 36),
            Expanded(
              child: CelestialPlayBoard(
                session: session,
                tier: ProfileFrameTier.neutral,
                cornerLegalPreview: corners,
              ),
            ),
            SizedBox(
              key: const Key('offer-tray-frame'),
              height: 152,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: OfferTray(
                  offers: state.offers,
                  selectedIndex: session.view.selectedOfferIndex,
                  enabled: session.view.acceptsInput,
                  selectionLabel: 'Select',
                  translucentChrome: true,
                  onSelect: session.selectOffer,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _pumpPainted(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pump();
  final context = tester.element(find.byType(ArcadeBackdrop));
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage(ArcadeBackdrop.cloudAssetPath),
      context,
    );
    await precacheImage(
      AssetImage(
        GameBoardLevelFrameCatalog.assetPath(ProfileFrameTier.neutral),
      ),
      context,
    );
  });
  await tester.pump();
}

double _originalSide(Size viewport) {
  const header = 52.0 + 28.0 + 36.0;
  const tray = 152.0;
  const boardPad = 16.0;
  final width = viewport.width - boardPad;
  final height = viewport.height - header - tray - boardPad;
  return width < height ? width : height;
}

GameSession _session(int boardSize) {
  final profile = switch (boardSize) {
    6 => DifficultyProfile.medium,
    7 => DifficultyProfile.hard,
    _ => DifficultyProfile.easy,
  };
  final session = GameSession()
    ..startRound(profile: profile, seed: 64)
    ..selectOffer(0);
  return session;
}

Coordinate? _firstLegal(GameSession session) {
  final state = session.view.canonicalState!;
  final piece = state.offers[session.view.selectedOfferIndex!].pieceOrNull!;
  for (var row = 0; row < state.boardSize; row++) {
    for (var column = 0; column < state.boardSize; column++) {
      final at = Coordinate(row: row, column: column);
      if (canPlaceAt(
        boardSize: state.boardSize,
        cells: state.cells,
        blocked: state.blocked,
        piece: piece,
        tap: at,
      )) {
        return at;
      }
    }
  }
  return null;
}
