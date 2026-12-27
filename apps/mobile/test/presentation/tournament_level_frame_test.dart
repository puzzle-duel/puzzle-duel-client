import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/accessible_board.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/dual_line_led.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/theme/app_theme.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    OwnPublicSettingsCoordinator.instance.reset();
    PublicProfileCache.instance.invalidate(-1);
  });

  test(
    'one profile read is shared and a later entry does not fetch again',
    () async {
      final api = _Api(_body(ProfileFrameTier.gold));
      final first = OwnPublicSettingsCoordinator.instance.load(
        api: api,
        epoch: 3,
        verified: true,
        progressionEnabled: true,
      );
      final second = OwnPublicSettingsCoordinator.instance.load(
        api: api,
        epoch: 3,
        verified: true,
        progressionEnabled: true,
      );
      await Future.wait([first, second]);
      expect(api.gets, 1);
      expect(
        PublicProfileCache.instance.tierForEpoch(3),
        ProfileFrameTier.gold,
      );
      await OwnPublicSettingsCoordinator.instance.load(
        api: api,
        epoch: 3,
        verified: true,
        progressionEnabled: true,
      );
      expect(api.gets, 1);
    },
  );

  test('guest, failure, logout and account switch stay isolated', () async {
    final api = _Api(_body(ProfileFrameTier.diamond));
    await OwnPublicSettingsCoordinator.instance.load(
      api: api,
      epoch: 1,
      verified: false,
      progressionEnabled: true,
    );
    expect(api.gets, 0);

    api.status = 503;
    await OwnPublicSettingsCoordinator.instance.load(
      api: api,
      epoch: 4,
      verified: true,
      progressionEnabled: true,
    );
    await OwnPublicSettingsCoordinator.instance.load(
      api: api,
      epoch: 4,
      verified: true,
      progressionEnabled: true,
    );
    expect(api.gets, 1);
    expect(PublicProfileCache.instance.tierForEpoch(4), isNull);

    api.status = 200;
    await OwnPublicSettingsCoordinator.instance.fetch(
      api: api,
      epoch: 4,
      force: true,
      progressionEnabled: true,
    );
    expect(api.gets, 2);
    expect(
      PublicProfileCache.instance.tierForEpoch(4),
      ProfileFrameTier.diamond,
    );

    PublicProfileCache.instance.invalidate(5);
    OwnPublicSettingsCoordinator.instance.reset();
    expect(PublicProfileCache.instance.tierForEpoch(4), isNull);
    expect(
      resolvePracticeBoardFrame(
        verified: true,
        progressionEnabled: true,
        cacheMatchesAccount: false,
        tier: ProfileFrameTier.infinity,
      ),
      ProfileFrameTier.neutral,
    );
  });

  test('an XP award updates progression without changing the league frame', () {
    final snap = ProgressionMath.snapshotForXp(
      ProgressionMath.thresholdXp(ProfileFrameTier.silver.minLevel),
    );
    PublicProfileCache.instance.publish(2, _settings(ProfileFrameTier.neutral));
    PublicProfileCache.instance.replaceProgression(
      2,
      PrivateProgression(
        level: snap.level,
        frameTier: snap.frameTier,
        totalXP: snap.totalXp,
        xpIntoLevel: snap.xpIntoLevel,
        xpRequiredForNextLevel: snap.levelCost,
        ruleVersion: ProgressionRule.version,
        revision: 5,
      ),
    );
    expect(PublicProfileCache.instance.tierForEpoch(2), ProfileFrameTier.neutral);
    expect(PublicProfileCache.instance.own?.progression?.revision, 5);
    PublicProfileCache.instance.replaceProgression(
      9,
      PrivateProgression(
        level: snap.level,
        frameTier: snap.frameTier,
        totalXP: snap.totalXp,
        xpIntoLevel: snap.xpIntoLevel,
        xpRequiredForNextLevel: snap.levelCost,
        ruleVersion: ProgressionRule.version,
        revision: 3,
      ),
    );
    expect(PublicProfileCache.instance.tierForEpoch(2), ProfileFrameTier.neutral);
    expect(PublicProfileCache.instance.own?.progression?.revision, 5);
    expect(PublicProfileCache.instance.epoch, 2);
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
        'ranked board ${boardSize}x$boardSize at ${viewport.width.toInt()}x${viewport.height.toInt()} keeps the grid',
        (tester) async {
          await tester.binding.setSurfaceSize(viewport);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final session = _session(boardSize);
          await tester.pumpWidget(_ranked(session, ProfileFrameTier.infinity));
          await tester.pump();
          expect(tester.takeException(), isNull);

          final board = tester.getSize(find.byKey(const Key('play-board')));
          expect(board.width, closeTo(board.height, 0.01));
          final cell = tester.getSize(
            find.byKey(const ValueKey('board-ink-0-0')),
          );
          expect(cell.width, closeTo(cell.height, 0.01));
          final clip = tester.getRect(
            find
                .ancestor(
                  of: find.byKey(const Key('play-board')),
                  matching: find.byType(ClipRect),
                )
                .first,
          );
          final header = tester.getRect(find.byKey(const Key('ranked-header')));
          final timer = tester.getRect(find.byKey(const Key('ranked-timer')));
          final tray = tester.getRect(
            find.byKey(const Key('offer-tray-frame')),
          );
          expect(clip.overlaps(header), isFalse);
          expect(clip.overlaps(timer), isFalse);
          expect(clip.overlaps(tray), isFalse);
          expect(
            GameBoardLevelFrameCatalog.paintedRailInset(board.width),
            lessThan(9.4),
          );
          final bare = _session(boardSize);
          await tester.pumpWidget(_bare(bare));
          await tester.pump();
          final bareBoard = tester.getSize(find.byKey(const Key('play-board')));
          final bareCell = tester.getSize(
            find.byKey(const ValueKey('board-ink-0-0')),
          );
          expect(board.width, closeTo(bareBoard.width, 0.5));
          expect(cell.width, closeTo(bareCell.width, 0.5));
        },
      );
    }
  }

  testWidgets('ranked play uses the shared corner mark and a bare tray', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = _session(5)..selectOffer(0);
    await tester.pumpWidget(_ranked(session, ProfileFrameTier.neutral));
    await tester.pump();
    final board = tester.widget<AccessibleBoard>(find.byType(AccessibleBoard));
    expect(board.hideBlockedMark, isTrue);
    expect(board.cornerLegalPreview, isTrue);
    expect(board.decorativeBorder, isFalse);
    expect(find.byType(DualLineLedLayer), findsOneWidget);
    expect(find.byType(DualLineLedSlot), findsWidgets);
    final boxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(OfferTray),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(boxes, hasLength(3));
    final before = session.view.canonicalState!.turnsUsed;
    session.submitTap(_legal(session)!);
    await tester.pump();
    expect(session.view.canonicalState!.turnsUsed, greaterThan(before));
    final played = session.view.canonicalState!.turnsUsed;
    PublicProfileCache.instance.publish(1, _settings(ProfileFrameTier.mythic));
    await tester.pump();
    expect(session.view.canonicalState!.turnsUsed, played);
    expect(find.text('E1'), findsOneWidget);
    expect(find.text('Idle 4:30'), findsOneWidget);
    expect(
      tester
          .widget<Image>(
            find.descendant(
              of: find.byKey(const Key('level-board-frame')),
              matching: find.byType(Image),
            ),
          )
          .image,
      isA<AssetImage>().having(
        (image) => (image).assetName,
        'assetName',
        'assets/game_board_frames/mythic.png',
      ),
    );
  });
}

final class _Hold extends StatefulWidget {
  const _Hold({required this.session, required this.tier});

  final GameSession session;
  final ProfileFrameTier tier;

  @override
  State<_Hold> createState() => _HoldState();
}

final class _HoldState extends State<_Hold> {
  int stamp = 7;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: PublicProfileCache.instance,
      builder: (context, _) {
        final live = PublicProfileCache.instance.tierForEpoch(1) ?? widget.tier;
        return Column(
          children: [
            SizedBox(
              key: const Key('ranked-header'),
              height: 52,
              child: Text('E1', key: Key('stamp-$stamp')),
            ),
            const SizedBox(
              key: Key('ranked-timer'),
              height: 40,
              child: Text('Idle 4:30'),
            ),
            const SizedBox(height: 48, child: Text('Clear lines')),
            const SizedBox(key: Key('play-feedback'), height: 44),
            Expanded(
              child: CelestialPlayBoard(session: widget.session, tier: live),
            ),
            SizedBox(
              key: const Key('offer-tray-frame'),
              height: 152,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: OfferTray(
                  offers:
                      widget.session.view.canonicalState?.offers ??
                      const [OfferEmpty(), OfferEmpty(), OfferEmpty()],
                  selectedIndex: widget.session.view.selectedOfferIndex,
                  enabled: true,
                  selectionLabel: 'Select',
                  translucentChrome: true,
                  onSelect: widget.session.selectOffer,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Widget _ranked(GameSession session, ProfileFrameTier tier) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      backgroundColor: Colors.transparent,
      body: _Hold(session: session, tier: tier),
    ),
  );
}

Widget _bare(GameSession session) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: PuzzleDuelTheme.dark(),
    home: Scaffold(
      body: Column(
        children: [
          const SizedBox(key: Key('ranked-header'), height: 52),
          const SizedBox(key: Key('ranked-timer'), height: 40),
          const SizedBox(height: 48),
          const SizedBox(height: 44),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = constraints.biggest.shortestSide;
                  return Center(
                    child: SizedBox(
                      key: const Key('play-board'),
                      width: side,
                      height: side,
                      child: AccessibleBoard(
                        session: session,
                        view: session.view,
                        decorativeBorder: true,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(key: Key('offer-tray-frame'), height: 152),
        ],
      ),
    ),
  );
}

GameSession _session(int boardSize) {
  final profile = switch (boardSize) {
    6 => DifficultyProfile.medium,
    7 => DifficultyProfile.hard,
    _ => DifficultyProfile.easy,
  };
  return GameSession()..startRound(profile: profile, seed: 64);
}

Coordinate? _legal(GameSession session) {
  final state = session.view.canonicalState;
  final piece = state?.offers[session.view.selectedOfferIndex ?? 0].pieceOrNull;
  if (state == null || piece == null) return null;
  for (var row = 0; row < state.boardSize; row++) {
    for (var column = 0; column < state.boardSize; column++) {
      final tap = Coordinate(row: row, column: column);
      if (canPlaceAt(
        boardSize: state.boardSize,
        cells: state.cells,
        blocked: state.blocked,
        piece: piece,
        tap: tap,
      )) {
        return tap;
      }
    }
  }
  return null;
}

final class _Api extends UatApi {
  _Api(this.body) : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer t');

  Object? body;
  int status = 200;
  int gets = 0;

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    gets++;
    return UatHttpResult(status, body);
  }
}

Map<String, Object?> _body(ProfileFrameTier tier) {
  return {
    'publicId': '11111111-1111-4111-8111-111111111111',
    'nickname': 'Ada',
    'profileRevision': 1,
    'showcase': <Object?>[],
    'tournamentRecords': <Object?>[],
    'tournamentRecordsVisible': false,
    'visibilityTermsAccepted': false,
    'visibilityTermsApproved': false,
    'blockedPublicIds': <Object?>[],
    'progression': _progressionJson(tier),
    'league': {'leagueId': tier == ProfileFrameTier.neutral ? 'iron' : tier.wire, 'division': 0},
  };
}

Object? _progressionJson(ProfileFrameTier tier) {
  final snap = ProgressionMath.snapshotForXp(
    ProgressionMath.thresholdXp(tier.minLevel),
  );
  return {
    'level': snap.level,
    'frameTier': snap.frameTier.wire,
    'totalXP': snap.totalXp,
    'xpIntoLevel': snap.xpIntoLevel,
    'xpRequiredForNextLevel': snap.levelCost,
    'ruleVersion': ProgressionRule.version,
    'revision': 4,
  };
}

OwnPublicSettings _settings(ProfileFrameTier tier) {
  return parseOwnPublicSettings(_body(tier), progressionEnabled: true)!;
}
