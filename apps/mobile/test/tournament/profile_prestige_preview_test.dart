import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/own_public_identity_card.dart';
import 'package:puzzle_duel_mobile/tournament/player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile_editor.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

const _id = '11111111-1111-4111-8111-111111111111';

void main() {
  setUp(() {
    HttpOverrides.global = _AllowlistedPngOverrides();
    PublicProfileCache.instance.invalidate(-1);
  });
  tearDown(() {
    HttpOverrides.global = null;
  });

  for (final count in [0, 1, 3]) {
    testWidgets('shared hero fits $count earned badges on narrow screens', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final badges = [
        for (var i = 0; i < count; i++)
          PublicShowcaseBadge(
            badgeId: [
              BadgeId.loyalty,
              BadgeId.practiceMaster,
              BadgeId.onTime,
            ][i],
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

  testWidgets('preview renders only server projection and has no mutations', (
    tester,
  ) async {
    final api = _ProfileApi();
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(
          controller: controller,
          publicId: _id,
          preview: true,
        ),
      ),
    );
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
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(controller: controller, publicId: _id),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-hero')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-report')), findsOneWidget);
    expect(find.byKey(const Key('public-profile-block')), findsOneWidget);
  });

  testWidgets('denied preview has retry and never displays identity', (
    tester,
  ) async {
    final api = _ProfileApi(status: 404);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(
          controller: controller,
          publicId: _id,
          preview: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-hero')), findsNothing);
    expect(find.byKey(const Key('public-profile-retry')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-profile-retry')));
    await tester.pumpAndSettle();
    expect(api.paths.length, 2);
  });

  testWidgets('account change discards delayed public preview response', (
    tester,
  ) async {
    final gate = Completer<void>();
    final api = _ProfileApi(gate: gate.future);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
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
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    controller.markAccountStateUpdated();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Public fallback'), findsNothing);
    expect(find.byKey(const Key('profile-hero')), findsNothing);
  });

  testWidgets('loading hides identity until the public profile responds', (
    tester,
  ) async {
    final gate = Completer<void>();
    final api = _ProfileApi(gate: gate.future);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(
          controller: controller,
          publicId: _id,
          preview: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('public-profile-loading')), findsOneWidget);
    expect(find.byKey(const Key('profile-hero')), findsNothing);
    expect(find.text('Public fallback'), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-hero')), findsOneWidget);
  });

  testWidgets('mismatched public id is an error, not another player', (
    tester,
  ) async {
    final api = _ProfileApi(publicId: _otherId);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(
          controller: controller,
          publicId: _id,
          preview: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-hero')), findsNothing);
    expect(find.text('Public fallback'), findsNothing);
    expect(find.byKey(const Key('public-profile-retry')), findsOneWidget);
  });

  testWidgets('empty records and off-allowlist photo stay closed', (
    tester,
  ) async {
    final api = _ProfileApi(
      photoUrl: 'https://evil.example/private.png',
      records: const [],
    );
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(controller: controller, publicId: _id),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-records-empty')), findsOneWidget);
    expect(find.byType(PublicTournamentRecordCard), findsNothing);
    expect(find.byIcon(Icons.share), findsNothing);
    expect(find.text('Verified account'), findsNothing);
    final photo = tester.widget<ProviderPhoto>(find.byType(ProviderPhoto));
    expect(photo.photoUrl, 'https://evil.example/private.png');
    expect(find.byIcon(Icons.person), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('https://evil.example/private.png')),
      findsNothing,
    );
  });

  testWidgets('allowlisted photo and three equal slots on a wide screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final handle = tester.ensureSemantics();
    try {
      const photo = 'https://lh3.googleusercontent.com/a/public';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfileHero(
                nickname: 'LongPlayerNickname20',
                photoUrl: photo,
                showcase: _badges(3),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final frame = tester.widget<Container>(
        find.byKey(const Key('profile-hero-photo-frame')),
      );
      final decoration = frame.decoration! as BoxDecoration;
      expect(decoration.border, Border.all(color: GameTokens.border, width: 2));
      expect(
        tester.widget<ProviderPhoto>(find.byType(ProviderPhoto)).size,
        104,
      );
      expect(find.byKey(const ValueKey<String>(photo)), findsOneWidget);
      final first = tester
          .getSize(find.byKey(const ValueKey('profile-showcase-slot-1')))
          .width;
      final second = tester
          .getSize(find.byKey(const ValueKey('profile-showcase-slot-2')))
          .width;
      final third = tester
          .getSize(find.byKey(const ValueKey('profile-showcase-slot-3')))
          .width;
      expect(first, second);
      expect(second, third);
      expect(first, greaterThan(80));
      expect(find.text('Silver'), findsNWidgets(3));
      expect(find.text('Loyal Player'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Loyal Player, ×10, Silver')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('Turkish preview copy, prestige and grouped score', (
    tester,
  ) async {
    final api = _ProfileApi(showcase: _badgeJson());
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      TournamentLocale(
        locale: const Locale('tr'),
        child: MaterialApp(
          home: PublicPlayerProfileScreen(
            controller: controller,
            publicId: _id,
            preview: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Önizleme'), findsOneWidget);
    expect(find.text('Önizle'), findsNothing);
    expect(find.textContaining('Giriş yapmış'), findsOneWidget);
    expect(find.text('Rozet vitrini'), findsOneWidget);
    expect(find.text('Gümüş'), findsOneWidget);
    expect(find.text('Sadakat'), findsOneWidget);
    expect(find.text('Etkinlik'), findsOneWidget);
    // Option C 253 hero + showcase pushes records below the first ListView
    // cache window; scroll before asserting score/board labels.
    await tester.scrollUntilVisible(
      find.byKey(const Key('public-record-easy')),
      240,
    );
    expect(find.text('2.800'), findsOneWidget);
    expect(find.text('Kolay · 5×5'), findsOneWidget);
    expect(find.byIcon(Icons.share), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('account change dismisses a preview covered by a dialog', (
    tester,
  ) async {
    final api = _ProfileApi();
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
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
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(PublicPlayerProfileScreen));
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(title: Text('Hold')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hold'), findsOneWidget);
    controller.markAccountStateUpdated();
    await tester.pumpAndSettle();
    expect(find.text('Hold'), findsNothing);
    expect(find.text('Public fallback'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('preview button loads the public profile, not own settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const ownPhoto = 'https://lh3.googleusercontent.com/a/own-private';
    const publicPhoto = 'https://lh4.googleusercontent.com/a/public-projection';
    final api = _SwitchingApi(
      ownNickname: 'OnlyOnOwn',
      publicNickname: 'SeenByOthers',
      ownPhoto: ownPhoto,
      publicPhoto: publicPhoto,
    );
    final session = _verifiedSession();
    final controller = _controller(api, sessionAuth: session);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OwnPublicIdentityCard(
            controller: controller,
            previewFeatureEnabled: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('OnlyOnOwn'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>(ownPhoto)), findsOneWidget);
    expect(find.byKey(const Key('profile-public-preview')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-public-preview')));
    await tester.pumpAndSettle();
    expect(api.paths, [
      '/v1/profile/me/public-settings',
      '/v1/players/$_id/profile',
    ]);
    expect(api.mutations, isEmpty);
    expect(find.text('SeenByOthers'), findsOneWidget);
    expect(find.text('OnlyOnOwn'), findsNothing);
    expect(find.byKey(const ValueKey<String>(publicPhoto)), findsOneWidget);
    expect(find.byKey(const ValueKey<String>(ownPhoto)), findsNothing);
    expect(find.text('Preview'), findsWidgets);
    expect(find.byKey(const Key('public-profile-report')), findsNothing);
    expect(find.byKey(const Key('public-profile-block')), findsNothing);
  });

  testWidgets('recreated own identity shows the fresh settings response', (
    tester,
  ) async {
    final api = _SwitchingApi(
      ownNickname: 'BeforeEdit',
      publicNickname: 'AfterEdit',
    );
    final controller = _controller(api);
    addTearDown(controller.dispose);
    Future<void> pumpCard(String revision) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OwnPublicIdentityCard(
              key: ValueKey(revision),
              controller: controller,
            ),
          ),
        ),
      );
    }

    await pumpCard('1');
    await tester.pumpAndSettle();
    expect(find.text('BeforeEdit'), findsOneWidget);
    api.ownNickname = 'AfterEdit';
    await pumpCard('2');
    await tester.pumpAndSettle();
    expect(find.text('AfterEdit'), findsOneWidget);
    expect(find.text('BeforeEdit'), findsNothing);
    expect(
      api.paths
          .where((path) => path == '/v1/profile/me/public-settings')
          .length,
      2,
    );
  });

  testWidgets('own identity stays on loading until settings arrive', (
    tester,
  ) async {
    final gate = Completer<void>();
    final api = _SwitchingApi(ownNickname: 'Ready', gate: gate.future);
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OwnPublicIdentityCard(controller: controller)),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('own-public-loading')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('own-public-loading'))).height,
      greaterThan(300),
    );
    expect(find.byKey(const Key('profile-public-preview')), findsNothing);
    expect(find.text('Ready'), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
  });

  testWidgets('scrolling the hero offscreen does not clamp offset or refetch', (
    tester,
  ) async {
    final api = _SwitchingApi(ownNickname: 'AlphaName');
    final controller = _controller(api);
    addTearDown(controller.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: [
              OwnPublicIdentityCard(controller: controller),
              const SizedBox(key: Key('profile-tail'), height: 2400),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AlphaName'), findsOneWidget);
    expect(_settingsGets(api), 1);
    final extent = scroll.position.maxScrollExtent;
    scroll.jumpTo(1600);
    await tester.pump();
    expect(scroll.position.pixels, 1600);
    expect(scroll.position.maxScrollExtent, extent);
    scroll.jumpTo(700);
    await tester.pump();
    expect(scroll.position.pixels, 700);
    expect(scroll.position.maxScrollExtent, extent);
    expect(_settingsGets(api), 1);
    expect(find.byKey(const Key('own-public-loading')), findsNothing);
    expect(find.text('AlphaName', skipOffstage: false), findsOneWidget);
  });

  testWidgets('delayed same-account refresh keeps the hero and the offset', (
    tester,
  ) async {
    final api = _SwitchingApi(ownNickname: 'AlphaName');
    final controller = _controller(api);
    addTearDown(controller.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final token = ValueNotifier<int>(0);
    addTearDown(token.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<int>(
            valueListenable: token,
            builder: (context, reloadToken, _) => ListView(
              controller: scroll,
              children: [
                OwnPublicIdentityCard(
                  controller: controller,
                  reloadToken: reloadToken,
                ),
                const SizedBox(height: 2400),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scroll.jumpTo(700);
    await tester.pump();
    final extent = scroll.position.maxScrollExtent;
    final gate = Completer<void>();
    api.gate = gate.future;
    api.ownNickname = 'BetaNameX';
    token.value = 1;
    await tester.pump();
    expect(find.text('AlphaName', skipOffstage: false), findsOneWidget);
    expect(find.byKey(const Key('own-public-loading')), findsNothing);
    expect(scroll.position.pixels, 700);
    expect(scroll.position.maxScrollExtent, extent);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('BetaNameX', skipOffstage: false), findsOneWidget);
    expect(find.text('AlphaName', skipOffstage: false), findsNothing);
    expect(scroll.position.pixels, 700);
    expect(_settingsGets(api), 2);
  });

  testWidgets(
    'account change clears the previous hero before the next response',
    (tester) async {
      final api = _SwitchingApi(ownNickname: 'AlphaName');
      final controller = _controller(api, sessionAuth: _verifiedSession());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: OwnPublicIdentityCard(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AlphaName'), findsOneWidget);
      final gate = Completer<void>();
      api.gate = gate.future;
      api.ownNickname = 'OtherAcct';
      controller.markAccountStateUpdated();
      await tester.pump();
      expect(find.text('AlphaName'), findsNothing);
      expect(find.text('OtherAcct'), findsNothing);
      expect(find.byKey(const Key('own-public-loading')), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('OtherAcct'), findsOneWidget);
    },
  );

  testWidgets(
    'limited visibility explains a hidden showcase without accepting it',
    (tester) async {
      const showcase = [
        {
          'badgeId': 'practice_master',
          'earnedCount': 11,
          'prestige': 'silver',
          'presentation': 'practice',
          'slot': 1,
        },
      ];
      final api = _SwitchingApi(
        ownNickname: 'OnlyOnOwn',
        publicNickname: 'Player-1A2B',
        termsAccepted: false,
        ownShowcase: showcase,
      );
      final controller = _controller(api, sessionAuth: _verifiedSession());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OwnPublicIdentityCard(
                controller: controller,
                previewFeatureEnabled: true,
                onManageVisibility: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('OnlyOnOwn'), findsOneWidget);
      expect(find.text('Practice Master'), findsOneWidget);
      expect(find.byKey(const Key('own-visibility-limited')), findsOneWidget);
      expect(api.mutations, isEmpty);
      await tester.tap(find.byKey(const Key('profile-public-preview')));
      await tester.pumpAndSettle();
      expect(find.text('Player-1A2B'), findsOneWidget);
      expect(find.text('OnlyOnOwn'), findsNothing);
      expect(find.byKey(const Key('preview-showcase-hidden')), findsOneWidget);
      expect(find.byKey(const Key('profile-showcase-empty')), findsNothing);
      expect(find.byKey(const Key('public-profile-report')), findsNothing);
      expect(api.mutations, isEmpty);
      api.termsAccepted = true;
      api.publicNickname = 'OnlyOnOwn';
      api.publicShowcase = showcase;
      Navigator.of(tester.element(find.byType(PublicPlayerProfileScreen)))
          .pop();
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OwnPublicIdentityCard(
                controller: controller,
                previewFeatureEnabled: true,
                reloadToken: 1,
                onManageVisibility: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('own-visibility-limited')), findsNothing);
      await tester.tap(find.byKey(const Key('profile-public-preview')));
      await tester.pumpAndSettle();
      expect(find.text('OnlyOnOwn'), findsOneWidget);
      expect(find.text('Player-1A2B'), findsNothing);
      expect(find.byKey(const Key('preview-showcase-hidden')), findsNothing);
      expect(find.text('Practice Master'), findsOneWidget);
    },
  );

  testWidgets('back and title stay pinned while the public profile scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 280);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = _ProfileApi();
    final controller = _controller(api);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: PublicPlayerProfileScreen(
          controller: controller,
          publicId: _id,
          preview: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.byKey(const Key('nav-back')));
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const Key('nav-back'))), before);
    expect(find.byKey(const Key('nav-back')).hitTestable(), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
  });

  test('refresh classification separates blips from rejected projections', () {
    expect(publicProfileRefreshIsTransient(status: 200, parsed: true), isFalse);
    expect(
      publicProfileRefreshIsTransient(status: 200, parsed: false),
      isFalse,
    );
    for (final status in [401, 403, 404, 400]) {
      expect(
        publicProfileRefreshIsTransient(status: status, parsed: false),
        isFalse,
      );
    }
    expect(
      publicProfileRefreshIsTransient(
        status: 200,
        parsed: false,
        category: UatFailureCategory.malformed,
      ),
      isFalse,
    );
    for (final status in [0, 408, 429, 500, 503]) {
      expect(
        publicProfileRefreshIsTransient(status: status, parsed: false),
        isTrue,
      );
    }
    expect(
      publicProfileRefreshIsTransient(
        status: 0,
        parsed: false,
        category: UatFailureCategory.offline,
      ),
      isTrue,
    );
  });

  testWidgets(
    'same epoch cache cannot paint another controller before its response',
    (tester) async {
      final gate = Completer<void>();
      final api = _SwitchingApi(
        ownNickname: 'BetaOnly',
        ownPhoto: 'https://beta.example/photo.png',
        gate: gate.future,
      );
      final controller = _controller(api, sessionAuth: _verifiedSession());
      addTearDown(controller.dispose);
      PublicProfileCache.instance
        ..epoch = controller.accountStateEpoch
        ..own = OwnPublicSettings(
          publicId: _id,
          nickname: 'AlphaFromCache',
          profileRevision: 4,
          showcase: _badges(3),
          tournamentRecords: const [],
          tournamentRecordsVisible: false,
          visibilityTermsAccepted: true,
          visibilityTermsApproved: true,
          providerPhotoUrl: 'https://alpha.example/photo.png',
        );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OwnPublicIdentityCard(
              controller: controller,
              previewFeatureEnabled: true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('own-public-loading')), findsOneWidget);
      expect(find.text('AlphaFromCache'), findsNothing);
      expect(find.text('Practice Master'), findsNothing);
      expect(find.text('BetaOnly'), findsNothing);
      expect(_photoUrl('alpha.example'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('BetaOnly'), findsOneWidget);
      expect(find.text('AlphaFromCache'), findsNothing);
      expect(find.text('Practice Master'), findsNothing);
      expect(_photoUrl('alpha.example'), findsNothing);
      expect(_photoUrl('beta.example'), findsOneWidget);
    },
  );

  testWidgets('replacing the controller drops the previous in-flight profile', (
    tester,
  ) async {
    final gateA = Completer<void>();
    final gateB = Completer<void>();
    final apiA = _SwitchingApi(
      ownNickname: 'AlphaName',
      ownPhoto: 'https://alpha.example/photo.png',
      ownShowcase: _badgeJson(),
      gate: gateA.future,
    );
    final apiB = _SwitchingApi(
      ownNickname: 'BetaNameX',
      ownPhoto: 'https://beta.example/photo.png',
      gate: gateB.future,
    );
    final controllerA = _controller(apiA, sessionAuth: _verifiedSession());
    final controllerB = _controller(apiB, sessionAuth: _verifiedSession());
    addTearDown(controllerA.dispose);
    addTearDown(controllerB.dispose);
    expect(controllerA.accountStateEpoch, controllerB.accountStateEpoch);

    Future<void> mount(TournamentController controller) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OwnPublicIdentityCard(
              controller: controller,
              previewFeatureEnabled: true,
            ),
          ),
        ),
      );
    }

    await mount(controllerA);
    await tester.pump();
    await mount(controllerB);
    await tester.pump();
    expect(find.text('AlphaName'), findsNothing);
    expect(_photoUrl('alpha.example'), findsNothing);
    expect(find.byType(BadgeMedallion), findsNothing);
    gateA.complete();
    await tester.pump();
    expect(find.text('AlphaName'), findsNothing);
    expect(_photoUrl('alpha.example'), findsNothing);
    expect(find.byType(BadgeMedallion), findsNothing);
    expect(find.byKey(const Key('own-public-loading')), findsOneWidget);
    gateB.complete();
    await tester.pumpAndSettle();
    expect(find.text('BetaNameX'), findsOneWidget);
    expect(find.text('AlphaName'), findsNothing);
    expect(_photoUrl('alpha.example'), findsNothing);
    expect(_photoUrl('beta.example'), findsOneWidget);
  });

  testWidgets('rejected refresh clears consent actions and cached identity', (
    tester,
  ) async {
    Future<void> expectCleared({
      int status = 200,
      bool malformed = false,
    }) async {
      final api = _SwitchingApi(
        ownNickname: 'ConsentName',
        ownPhoto: 'https://alpha.example/photo.png',
        ownShowcase: _badgeJson(),
        termsAccepted: false,
      );
      final controller = _controller(api, sessionAuth: _verifiedSession());
      addTearDown(controller.dispose);
      Future<void> mount(int token) {
        return tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: OwnPublicIdentityCard(
                  controller: controller,
                  previewFeatureEnabled: true,
                  reloadToken: token,
                  onManageVisibility: () {},
                ),
              ),
            ),
          ),
        );
      }

      await mount(0);
      await tester.pumpAndSettle();
      expect(find.text('ConsentName'), findsOneWidget);
      expect(find.byKey(const Key('own-visibility-settings')), findsOneWidget);
      expect(find.byKey(const Key('profile-public-preview')), findsOneWidget);
      api.ownStatus = status;
      api.ownMalformed = malformed;
      await mount(1);
      await tester.pumpAndSettle();
      expect(find.text('ConsentName'), findsNothing);
      expect(find.byKey(const Key('own-visibility-settings')), findsNothing);
      expect(find.byKey(const Key('own-visibility-limited')), findsNothing);
      expect(find.byKey(const Key('profile-public-preview')), findsNothing);
      expect(_photoUrl('alpha.example'), findsNothing);
      expect(find.byKey(const Key('own-public-error')), findsOneWidget);
      expect(find.byKey(const Key('own-public-stale')), findsNothing);
      expect(PublicProfileCache.instance.own, isNull);
    }

    await expectCleared(status: 401);
    await expectCleared(status: 403);
    await expectCleared(status: 404);
    await expectCleared(malformed: true);
  });

  testWidgets(
    'a transient refresh keeps the same account and says it is stale',
    (tester) async {
      final api = _SwitchingApi(
        ownNickname: 'StillHere',
        ownPhoto: 'https://beta.example/photo.png',
        ownShowcase: _badgeJson(),
        termsAccepted: false,
      );
      final controller = _controller(api, sessionAuth: _verifiedSession());
      addTearDown(controller.dispose);
      Future<void> mount(int token) {
        return tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: OwnPublicIdentityCard(
                  controller: controller,
                  previewFeatureEnabled: true,
                  reloadToken: token,
                  onManageVisibility: () {},
                ),
              ),
            ),
          ),
        );
      }

      await mount(0);
      await tester.pumpAndSettle();
      api.ownStatus = 503;
      await mount(1);
      await tester.pumpAndSettle();
      expect(find.text('StillHere'), findsOneWidget);
      expect(find.byKey(const Key('own-public-stale')), findsOneWidget);
      expect(find.byKey(const Key('own-public-retry')), findsOneWidget);
      expect(find.byKey(const Key('own-visibility-settings')), findsOneWidget);
      expect(_photoUrl('beta.example'), findsOneWidget);
      expect(find.byKey(const Key('own-public-error')), findsNothing);
      api.ownStatus = 0;
      await mount(2);
      await tester.pumpAndSettle();
      expect(find.text('StillHere'), findsOneWidget);
      expect(find.byKey(const Key('own-public-stale')), findsOneWidget);
    },
  );

  testWidgets(
    'public profile keeps a blip and clears an unauthorized projection',
    (tester) async {
      final api = _ProfileApi(nickname: 'PublicSeen');
      final controller = _controller(api);
      addTearDown(controller.dispose);
      Future<void> mount(int token) {
        return tester.pumpWidget(
          MaterialApp(
            home: PublicPlayerProfileScreen(
              controller: controller,
              publicId: _id,
              preview: true,
              visibilityLimited: true,
              showcaseHidden: true,
              reloadToken: token,
            ),
          ),
        );
      }

      await mount(0);
      await tester.pumpAndSettle();
      expect(find.text('PublicSeen'), findsOneWidget);
      expect(find.byKey(const Key('preview-showcase-hidden')), findsOneWidget);
      api.status = 503;
      await mount(1);
      await tester.pumpAndSettle();
      expect(find.text('PublicSeen'), findsOneWidget);
      expect(find.byKey(const Key('public-profile-stale')), findsOneWidget);
      expect(find.byKey(const Key('preview-showcase-hidden')), findsOneWidget);
      final gate = Completer<void>();
      api.gate = gate.future;
      api.status = 401;
      await mount(2);
      await tester.pump();
      expect(find.text('PublicSeen'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('PublicSeen'), findsNothing);
      expect(find.byKey(const Key('preview-showcase-hidden')), findsNothing);
      expect(find.byKey(const Key('preview-visibility-limited')), findsNothing);
      expect(find.byKey(const Key('public-profile-stale')), findsNothing);
      expect(find.text('This profile is not available.'), findsOneWidget);
    },
  );

  testWidgets(
    'public profile drops a malformed body and a replaced controller',
    (tester) async {
      final gateA = Completer<void>();
      final apiA = _ProfileApi(nickname: 'AlphaPublic', gate: gateA.future);
      final apiB = _ProfileApi(nickname: 'BetaPublic');
      final controllerA = _controller(apiA);
      final controllerB = _controller(apiB);
      addTearDown(controllerA.dispose);
      addTearDown(controllerB.dispose);

      Future<void> mount(TournamentController controller) {
        return tester.pumpWidget(
          MaterialApp(
            home: PublicPlayerProfileScreen(
              controller: controller,
              publicId: _id,
            ),
          ),
        );
      }

      await mount(controllerA);
      await tester.pump();
      await mount(controllerB);
      await tester.pump();
      expect(find.text('AlphaPublic'), findsNothing);
      gateA.complete();
      await tester.pump();
      expect(find.text('AlphaPublic'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('BetaPublic'), findsOneWidget);
      expect(find.text('AlphaPublic'), findsNothing);

      apiB.malformed = true;
      await tester.pumpWidget(
        MaterialApp(
          home: PublicPlayerProfileScreen(
            controller: controllerB,
            publicId: _id,
            reloadToken: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('BetaPublic'), findsNothing);
      expect(find.byKey(const Key('public-profile-stale')), findsNothing);
    },
  );

  testWidgets(
    'player profile keeps its offset across drag, edit, preview and refresh',
    (tester) async {
      tester.view.physicalSize = const Size(400, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _SwitchingApi(
        ownNickname: 'AlphaName',
        ownPhoto: 'https://beta.example/photo.png',
      );
      final controller = _controller(api, sessionAuth: _verifiedSession());
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: PlayerProfileScreen(
            controller: controller,
            publicIdentityEnabled: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AlphaName'), findsOneWidget);
      final back = tester.getTopLeft(find.byKey(const Key('nav-back')));
      final list = find.descendant(
        of: find.byType(PlayerProfileScreen),
        matching: find.byType(Scrollable),
      );
      ScrollPosition position() => tester.state<ScrollableState>(list).position;
      await tester.drag(list, const Offset(0, -80));
      await tester.pumpAndSettle();
      await tester.fling(list, const Offset(0, -500), 1500);
      await tester.pumpAndSettle();
      final held = position().pixels;
      expect(held, greaterThan(0));
      expect(tester.getTopLeft(find.byKey(const Key('nav-back'))), back);

      await tester.tap(find.byKey(const Key('profile-edit')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PublicProfileEditor),
          matching: find.byKey(const Key('nav-back')),
        ),
      );
      await tester.pumpAndSettle();
      expect(position().pixels, held);
      expect(tester.getTopLeft(find.byKey(const Key('nav-back'))), back);

      tester
          .widget<OutlinedButton>(
            find.byKey(
              const Key('profile-public-preview'),
              skipOffstage: false,
            ),
          )
          .onPressed
          ?.call();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PublicPlayerProfileScreen),
          matching: find.byKey(const Key('nav-back')),
        ),
      );
      await tester.pumpAndSettle();
      expect(position().pixels, held);
      expect(find.text('AlphaName', skipOffstage: false), findsOneWidget);

      final gate = Completer<void>();
      api.gate = gate.future;
      api.ownNickname = 'AfterRefresh';
      final refresh = tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      expect(position().pixels, held);
      expect(find.text('AlphaName', skipOffstage: false), findsOneWidget);
      expect(find.text('AfterRefresh', skipOffstage: false), findsNothing);
      gate.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(position().pixels, held);
      expect(find.text('AfterRefresh', skipOffstage: false), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const Key('nav-back'))), back);
    },
  );

  test('local practice copy stays separate from account showcase counts', () {
    final english = TournamentCopy(const Locale('en'));
    final turkish = TournamentCopy(const Locale('tr'));
    expect(english.profileLocalPracticeLine(0), contains('this device'));
    expect(english.profileLocalPracticeLine(0), contains('account'));
    expect(english.profileLocalPracticeLine(0), isNot(contains('×')));
    expect(turkish.profileLocalPracticeLine(0), contains('hesap'));
    expect(turkish.profileLocalPracticeLine(11), contains('11'));
    expect(turkish.profileLocalPracticeLine(11), isNot(contains('yok')));
  });
}

int _settingsGets(_SwitchingApi api) =>
    api.paths.where((path) => path == '/v1/profile/me/public-settings').length;

Finder _photoUrl(String host) {
  return find.byWidgetPredicate(
    (widget) =>
        widget is ProviderPhoto && (widget.photoUrl?.contains(host) ?? false),
  );
}

const _otherId = '22222222-2222-4222-8222-222222222222';
const _playerId = '33333333-3333-4333-8333-333333333333';

List<PublicShowcaseBadge> _badges(int count) => [
  for (var i = 0; i < count; i++)
    PublicShowcaseBadge(
      badgeId: [BadgeId.loyalty, BadgeId.practiceMaster, BadgeId.onTime][i],
      earnedCount: 10,
      prestige: BadgePrestige.silver,
      presentation: 'activity',
      slot: i + 1,
    ),
];

List<Map<String, Object?>> _badgeJson() => [
  {
    'badgeId': 'loyalty',
    'earnedCount': 10,
    'prestige': 'silver',
    'presentation': 'activity',
    'slot': 1,
  },
];

TournamentController _controller(UatApi api, {GuestAuthClient? sessionAuth}) {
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
    sessionAuth: sessionAuth,
  );
}

GuestAuthClient _verifiedSession() {
  final session = GuestAuthClient(
    origin: 'https://staging.puzzle-duel.app',
    credentials: _MemStore(),
  );
  session.debugSeedAccess(
    GuestAccess.parse(
      accessToken: _jwt(sub: _playerId, accountType: 'verified'),
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
  return session;
}

String _jwt({required String sub, required String accountType}) {
  String encode(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${encode({'alg': 'none'})}.${encode({'iss': 'https://staging.puzzle-duel.app', 'aud': 'puzzle-duel-api', 'sub': sub, 'account_type': accountType, 'fid': 'fid'})}.sig';
}

final class _MemStore implements GuestCredentialStore {
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> writeRefreshToken(String token) async {}
  @override
  Future<void> clearRefreshToken() async {}
  @override
  Future<String?> readPendingRotationId() async => null;
  @override
  Future<void> writePendingRotationId(String id) async {}
  @override
  Future<void> clearPendingRotationId() async {}
  @override
  Future<String?> readPendingLinkProvider() async => null;
  @override
  Future<void> writePendingLinkProvider(String encoded) async {}
  @override
  Future<void> clearPendingLinkProvider() async {}
  @override
  Future<String?> readIdentityBinding() async => null;
  @override
  Future<void> writeIdentityBinding(String encoded) async {}
  @override
  Future<void> clearIdentityBinding() async {}
  @override
  Future<String?> readVaultJournal() async => null;
  @override
  Future<void> writeVaultJournal(String encoded) async {}
  @override
  Future<void> clearVaultJournal() async {}
}

final class _ProfileApi extends UatApi {
  _ProfileApi({
    this.status = 200,
    this.gate,
    this.publicId = _id,
    this.photoUrl,
    this.records = _defaultRecords,
    this.showcase = const [],
    this.nickname = 'Public fallback',
  }) : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

  int status;
  Future<void>? gate;
  final String publicId;
  final String? photoUrl;
  final List<Map<String, Object?>> records;
  final List<Map<String, Object?>> showcase;
  String nickname;
  bool malformed = false;
  final List<String> paths = [];

  static const _defaultRecords = [
    {
      'difficulty': 'easy',
      'score': 2800,
      'rulesVersion': 'core-001.v3',
      'generatorVersion': 'gen-001.v1',
    },
  ];

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    paths.add(path);
    if (gate != null) await gate;
    if (malformed) {
      return UatHttpResult(200, {
        'publicId': publicId,
      }, category: UatFailureCategory.malformed);
    }
    return UatHttpResult(
      status,
      status == 200
          ? {
              'publicId': publicId,
              'nickname': nickname,
              'providerPhotoUrl': photoUrl,
              'showcase': showcase,
              'tournamentRecords': records,
            }
          : const <String, Object?>{},
      category: UatApi.categoryForStatus(status),
    );
  }
}

final class _SwitchingApi extends UatApi {
  _SwitchingApi({
    required this.ownNickname,
    this.publicNickname = 'SeenByOthers',
    this.ownPhoto,
    this.publicPhoto,
    this.gate,
    this.termsAccepted = true,
    this.ownShowcase = const [],
  }) : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

  String ownNickname;
  String publicNickname;
  final String? ownPhoto;
  final String? publicPhoto;
  Future<void>? gate;
  bool termsAccepted;
  bool termsApproved = true;
  int ownStatus = 200;
  bool ownMalformed = false;
  List<Map<String, Object?>> ownShowcase;
  List<Map<String, Object?>> publicShowcase = [];
  final List<String> paths = [];
  final List<String> mutations = [];

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    paths.add(path);
    if (gate != null) await gate;
    if (path == '/v1/profile/me/public-settings') {
      if (ownMalformed) {
        return const UatHttpResult(200, {
          'publicId': _id,
        }, category: UatFailureCategory.malformed);
      }
      return UatHttpResult(
        ownStatus,
        ownStatus == 200
            ? {
                'publicId': _id,
                'nickname': ownNickname,
                'profileRevision': 1,
                'providerPhotoUrl': ownPhoto,
                'showcase': ownShowcase,
                'tournamentRecords': <Object?>[],
                'tournamentRecordsVisible': false,
                'visibilityTermsAccepted': termsAccepted,
                'visibilityTermsApproved': termsApproved,
                'blockedPublicIds': <String>[],
              }
            : const <String, Object?>{},
        category: UatApi.categoryForStatus(ownStatus),
      );
    }
    if (path.contains('/badges') || path.contains('personal-records')) {
      return const UatHttpResult(404, {});
    }
    return UatHttpResult(200, {
      'publicId': _id,
      'nickname': publicNickname,
      'providerPhotoUrl': publicPhoto,
      'showcase': publicShowcase,
      'tournamentRecords': <Object?>[],
    });
  }

  @override
  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) async {
    mutations.add('POST $path');
    return const UatHttpResult(500, {});
  }

  @override
  Future<UatHttpResult> put(String path, [Object? body]) async {
    mutations.add('PUT $path');
    return const UatHttpResult(500, {});
  }

  @override
  Future<UatHttpResult> patchJson(String path, Object body) async {
    mutations.add('PATCH $path');
    return const UatHttpResult(500, {});
  }

  @override
  Future<UatHttpResult> delete(String path) async {
    mutations.add('DELETE $path');
    return const UatHttpResult(500, {});
  }
}

final _png = Uint8List.fromList(const <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

final class _AllowlistedPngOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _PngClient();
}

final class _PngClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _PngRequest();

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _PngRequest implements HttpClientRequest {
  @override
  bool followRedirects = false;

  @override
  Future<HttpClientResponse> close() async => _PngResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _PngResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  int get statusCode => HttpStatus.ok;

  @override
  bool get isRedirect => false;

  @override
  HttpHeaders get headers => _EmptyHeaders();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[_png]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _EmptyHeaders implements HttpHeaders {
  @override
  String? value(String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
