import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile_editor.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('editor shows read-only provider photo and saves nickname only', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd61-editor');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final api = _EditorScriptedApi([
      _settingsResponse(
        revision: 3,
        photo: 'https://lh3.googleusercontent.com/a/ok',
      ),
      _settingsResponse(
        revision: 4,
        nickname: 'Ada2',
        photo: 'https://lh3.googleusercontent.com/a/ok',
      ),
    ]);
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer verified',
        playerLabel: 'editor',
      ),
      api: api,
      stateDirectory: directory,
      identity: PracticeIdentityStore(directory),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PublicProfileEditor(
          controller: controller,
          earned: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('provider-photo-readonly')), findsOneWidget);
    expect(find.byKey(const Key('avatar-gallery')), findsNothing);
    expect(find.byKey(const Key('avatar-remove')), findsNothing);

    await tester.enterText(find.byKey(const Key('public-nickname')), 'Ada2');
    await tester.ensureVisible(find.byKey(const Key('public-profile-save')));
    await tester.tap(find.byKey(const Key('public-profile-save')));
    await tester.pumpAndSettle();

    expect(api.patchBodies, isNotEmpty);
    final body = api.patchBodies.last;
    expect(body['nickname'], 'Ada2');
    expect(body.containsKey('avatarKey'), isFalse);
    expect(body.containsKey('providerPhotoUrl'), isFalse);
    expect(body['profileRevision'], 3);
  });

  testWidgets('account switch during load does not apply stale settings', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd61-editor-switch');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final gate = Completer<void>();
    final api = _EditorScriptedApi([
      _settingsResponse(revision: 1),
    ], delayBeforeRespond: gate.future);
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer verified',
        playerLabel: 'editor',
      ),
      api: api,
      stateDirectory: directory,
      identity: PracticeIdentityStore(directory),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PublicProfileEditor(
          controller: controller,
          earned: const [],
        ),
      ),
    );
    await tester.pump();
    controller.markAccountStateUpdated();
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-nickname')), findsNothing);
  });
}

Map<String, Object?> _settingsResponse({
  required int revision,
  String nickname = 'Ada',
  String? photo,
}) {
  return {
    'publicId': '11111111-1111-4111-8111-111111111111',
    'nickname': nickname,
    'profileRevision': revision,
    'providerPhotoUrl': photo,
    'showcase': <Object?>[],
    'tournamentRecords': <Object?>[],
    'tournamentRecordsVisible': true,
    'visibilityTermsAccepted': true,
    'visibilityTermsApproved': true,
    'blockedPublicIds': <String>[],
  };
}

final class _EditorScriptedApi extends UatApi {
  _EditorScriptedApi(this._responses, {this.delayBeforeRespond})
      : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

  final List<Object?> _responses;
  final Future<void>? delayBeforeRespond;
  final List<Map<String, Object?>> patchBodies = [];
  var _index = 0;

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    if (delayBeforeRespond != null) await delayBeforeRespond;
    final body = _index < _responses.length ? _responses[_index++] : null;
    return UatHttpResult(200, body);
  }

  @override
  Future<UatHttpResult> patchJson(String path, Object body) async {
    if (body is Map<String, Object?>) {
      patchBodies.add(body);
    } else if (body is Map) {
      patchBodies.add({
        for (final entry in body.entries)
          entry.key.toString(): entry.value as Object?,
      });
    }
    final response = _index < _responses.length ? _responses[_index++] : body;
    return UatHttpResult(200, response);
  }
}
