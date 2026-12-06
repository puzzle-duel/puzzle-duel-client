import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

const _id = '11111111-1111-4111-8111-111111111111';

void main() {
  for (final count in [0, 1, 3]) {
    testWidgets('shared hero fits $count earned badges on narrow screens',
        (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final badges = [
        for (var i = 0; i < count; i++)
          PublicShowcaseBadge(
            badgeId: [BadgeId.loyalty, BadgeId.practiceMaster, BadgeId.onTime][i],
            earnedCount: 10,
            prestige: BadgePrestige.silver,
            presentation: 'activity',
            slot: i + 1,
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
              child: SingleChildScrollView(
                child: ProfileHero(
                  nickname: 'LongPlayerNickname20',
                  photoUrl: null,
                  showcase: badges,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(BadgeMedallion), findsNWidgets(count));
      expect(
        find.byKey(const Key('profile-showcase-empty')),
        count == 0 ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('preview renders only server projection and has no mutations',
      (tester) async {
    final api = _ProfileApi();
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: PublicPlayerProfileScreen(
        controller: controller,
        publicId: _id,
        preview: true,
      ),
    ));
    await tester.pumpAndSettle();
    expect(api.paths, ['/v1/players/$_id/profile']);
    expect(find.text('Public fallback'), findsOneWidget);
    expect(find.byKey(const Key('profile-hero')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-report')), findsNothing);
    expect(find.byKey(const Key('public-profile-block')), findsNothing);
    expect(find.byType(PublicTournamentRecordCard), findsOneWidget);
    expect(find.text('2,800'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('other profile retains report and block', (tester) async {
    final api = _ProfileApi();
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: PublicPlayerProfileScreen(controller: controller, publicId: _id),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-hero')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-report')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-block')), findsOneWidget);
  });

  testWidgets('denied preview has retry and never displays identity',
      (tester) async {
    final api = _ProfileApi(status: 404);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: PublicPlayerProfileScreen(
        controller: controller,
        publicId: _id,
        preview: true,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-hero')), findsNothing);
    expect(find.byKey(const Key('public-profile-retry')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-profile-retry')));
    await tester.pumpAndSettle();
    expect(api.paths.length, 2);
  });

  testWidgets('account change discards delayed public preview response',
      (tester) async {
    final gate = Completer<void>();
    final api = _ProfileApi(gate: gate.future);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        return Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PublicPlayerProfileScreen(
                  controller: controller,
                  publicId: _id,
                  preview: true,
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        );
      }),
    ));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    controller.markAccountStateUpdated();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Public fallback'), findsNothing);
    expect(find.byKey(const Key('profile-hero')), findsNothing);
  });
}

TournamentController _controller(UatApi api) {
  final dir = Directory.systemTemp.createTempSync('pzd61-profile-preview');
  addTearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return TournamentController(
    config: const UatConfig(
      baseUrl: 'https://staging.puzzle-duel.app',
      bearer: 'Bearer verified',
      playerLabel: 'preview',
    ),
    api: api,
    stateDirectory: dir,
    identity: PracticeIdentityStore(dir),
  );
}

final class _ProfileApi extends UatApi {
  _ProfileApi({this.status = 200, this.gate})
      : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

  final int status;
  final Future<void>? gate;
  final List<String> paths = [];

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    paths.add(path);
    if (gate != null) await gate;
    return UatHttpResult(status, {
      'publicId': _id,
      'nickname': 'Public fallback',
      'providerPhotoUrl': null,
      'showcase': [],
      'tournamentRecords': [
        {
          'difficulty': 'easy',
          'score': 2800,
          'rulesVersion': 'core-001.v3',
          'generatorVersion': 'gen-001.v1',
        },
      ],
    });
  }
}
