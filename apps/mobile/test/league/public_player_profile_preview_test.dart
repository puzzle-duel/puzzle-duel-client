import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_preview.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import '../tournament/tournament_command_test.dart' show ScriptedUatApi;

const _ada = '11111111-1111-4111-8111-111111111111';
const _bea = '22222222-2222-4222-8222-222222222222';

PublicPlayerProfile _profile({
  required String publicId,
  required String nickname,
  List<PublicShowcaseBadge> showcase = const [],
}) {
  return PublicPlayerProfile(
    publicId: publicId,
    nickname: nickname,
    showcase: showcase,
    tournamentRecords: const [],
    competition: const PublicLeagueCompetition(
      weekStart: '2026-12-21',
      state: 'OPEN',
      weeklyScore: 80,
      leagueRank: 2,
      summitRank: 5,
    ),
  );
}

TournamentController _controller(Directory dir) {
  return TournamentController(
    config: const UatConfig(
      baseUrl: 'https://staging.puzzle-duel.app',
      bearer: 'Bearer test',
      playerLabel: 'Verified',
    ),
    api: ScriptedUatApi(
      (method, path, body) async =>
          const UatHttpResult(404, {'error': 'NOT_FOUND'}),
    ),
    stateDirectory: dir,
    identity: PracticeIdentityStore(dir),
    haptics: const SilentTournamentHaptics(),
  );
}

void main() {
  setUp(() {
    PublicProfilePreviewCache.instance.bind(-1);
  });

  test('parsePublicPlayerProfile reads competition without inventing XP', () {
    final parsed = parsePublicPlayerProfile({
      'publicId': _ada,
      'nickname': 'Ada',
      'showcase': [
        {
          'badgeId': 'loyalty',
          'earnedCount': 10,
          'prestige': 'silver',
          'presentation': 'activity',
          'slot': 2,
        },
        {
          'badgeId': 'on_time',
          'earnedCount': 1,
          'prestige': 'bronze',
          'presentation': 'tournament',
          'slot': 1,
        },
      ],
      'tournamentRecords': [],
      'competition': {
        'weekStart': '2026-12-21',
        'state': 'OPEN',
        'weeklyScore': 80,
        'leagueRank': 2,
        'summitRank': null,
      },
    });
    expect(parsed, isNotNull);
    expect(parsed!.competition?.leagueRank, 2);
    expect(parsed.competition?.summitRank, isNull);
    expect(parsed.showcase.map((badge) => badge.slot), [2, 1]);
  });

  testWidgets('preview shows ordered showcase prestige and competition', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-preview');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final controller = _controller(dir);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: PublicPlayerProfilePreview(
            controller: controller,
            publicId: _ada,
            loader: (_) async => _profile(
              publicId: _ada,
              nickname: 'Ada',
              showcase: const [
                PublicShowcaseBadge(
                  badgeId: BadgeId.onTime,
                  earnedCount: 1,
                  prestige: BadgePrestige.bronze,
                  presentation: 'tournament',
                  slot: 1,
                ),
                PublicShowcaseBadge(
                  badgeId: BadgeId.loyalty,
                  earnedCount: 10,
                  prestige: BadgePrestige.silver,
                  presentation: 'activity',
                  slot: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ada'), findsOneWidget);
    expect(find.byKey(const Key('profile-showcase-slot-1')), findsOneWidget);
    expect(find.byKey(const Key('profile-showcase-slot-2')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-league-rank')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-summit-rank')), findsOneWidget);
    expect(find.textContaining('Lig sırası: #2'), findsOneWidget);
    expect(find.textContaining('Zirve sırası: #5'), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-showcase-slot-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('badge-detail-title')), findsOneWidget);
  });

  testWidgets('empty showcase stays empty and does not invent badges', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-preview-empty');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final controller = _controller(dir);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: PublicPlayerProfilePreview(
            controller: controller,
            publicId: _ada,
            loader: (_) async =>
                _profile(publicId: _ada, nickname: 'Ada', showcase: const []),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-showcase-empty')), findsOneWidget);
    expect(find.byKey(const Key('profile-showcase-slot-1')), findsNothing);
  });

  testWidgets('stale preview response cannot replace the active player', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-preview-stale');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final controller = _controller(dir);
    addTearDown(controller.dispose);
    final pending = Completer<PublicPlayerProfile?>();
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: PublicPlayerProfilePreview(
            controller: controller,
            publicId: _ada,
            loader: (publicId) {
              if (publicId == _ada) return pending.future;
              return Future.value(_profile(publicId: _bea, nickname: 'Bea'));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('public-profile-preview-loading')),
      findsOneWidget,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: PublicPlayerProfilePreview(
            controller: controller,
            publicId: _bea,
            loader: (publicId) async =>
                _profile(publicId: publicId, nickname: 'Bea'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    pending.complete(_profile(publicId: _ada, nickname: 'Ada'));
    await tester.pumpAndSettle();
    expect(find.text('Bea'), findsOneWidget);
    expect(find.text('Ada'), findsNothing);
  });

  testWidgets('closing the preview ignores a late response', (tester) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-preview-close');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final controller = _controller(dir);
    addTearDown(controller.dispose);
    final pending = Completer<PublicPlayerProfile?>();
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => PublicPlayerProfilePreview(
                      controller: controller,
                      publicId: _ada,
                      loader: (_) => pending.future,
                    ),
                  );
                },
                child: const Text('open'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('public-profile-preview-close')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    pending.complete(_profile(publicId: _ada, nickname: 'Ada'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ada'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview error keeps retry and does not invent stats', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-preview-error');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final controller = _controller(dir);
    addTearDown(controller.dispose);
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: PublicPlayerProfilePreview(
            controller: controller,
            publicId: _ada,
            loader: (_) async {
              attempts += 1;
              if (attempts == 1) return null;
              return _profile(publicId: _ada, nickname: 'Ada');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-profile-preview-error')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('public-profile-preview-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Ada'), findsOneWidget);
  });
}
