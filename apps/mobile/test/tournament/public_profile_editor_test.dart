import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_progress.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_top_banner.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/public_avatar_picker.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile_editor.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

String _jwt({required String sub}) {
  final header = base64Url
      .encode(utf8.encode(jsonEncode({'alg': 'none'})))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'iss': 'https://staging.puzzle-duel.app',
            'aud': 'puzzle-duel-api',
            'sub': sub,
            'account_type': 'verified',
            'fid': 'fid',
          }),
        ),
      )
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/a6kAAAAASUVORK5CYII=',
);

final class _MemStore implements GuestCredentialStore {
  String? token;
  @override
  Future<String?> readRefreshToken() async => token;
  @override
  Future<void> writeRefreshToken(String value) async => token = value;
  @override
  Future<void> clearRefreshToken() async => token = null;
  @override
  Future<String?> readPendingRotationId() async => null;
  @override
  Future<void> writePendingRotationId(String id) async {}
  @override
  Future<void> clearPendingRotationId() async {}
  @override
  Future<String?> readPendingLinkProvider() async => null;
  @override
  Future<void> writePendingLinkProvider(String provider) async {}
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

void main() {
  testWidgets('upload requires authoritative sync before save can proceed', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync(
      'pzd61-editor-upload',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    final syncGate = Completer<UatHttpResult>();
    var settingsGetCount = 0;
    final api = _api((method, path, body) async {
      if (path == '/v1/profile/me/public-settings' && method == 'GET') {
        settingsGetCount += 1;
        if (settingsGetCount == 1) return _settingsResponse(revision: 3);
        return syncGate.future;
      }
      if (path == '/v1/profile/me/avatar' && method == 'PUT') {
        return const UatHttpResult(202, {
          'accepted': true,
          'public': false,
          'profileRevision': 4,
          'objectId': 'd84b3fe2-d75d-4cd2-b8cd-f8662449089a',
          'objectRevision': 2,
        });
      }
      return null;
    });
    await _pumpHome(tester, api, directory);
    final controller = _controllerOf(tester);
    await _openEditor(tester, controller);
    await tester.tap(find.byKey(const Key('avatar-gallery')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('avatar-preview-use')));
    await tester.pump();
    syncGate.complete(
      _settingsResponse(revision: 4, customAvatarPending: true),
    );
    await _waitEditorReady(tester);
    expect(settingsGetCount, 2);
  });

  testWidgets('delete requires authoritative sync before save can proceed', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync(
      'pzd61-editor-delete',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    final syncGate = Completer<UatHttpResult>();
    var settingsGetCount = 0;
    final api = _api((method, path, body) async {
      if (path == '/v1/profile/me/public-settings' && method == 'GET') {
        settingsGetCount += 1;
        if (settingsGetCount == 1) {
          return _settingsResponse(
            revision: 8,
            avatarKey: 'avatar_09',
            customAvatarPublic: true,
          );
        }
        return syncGate.future;
      }
      if (path == '/v1/profile/me/avatar' && method == 'DELETE') {
        return const UatHttpResult(200, {
          'accepted': true,
          'public': false,
          'profileRevision': 9,
          'objectId': 'f952a815-d2c7-4267-8576-1ca7467a6b78',
          'objectRevision': 1,
        });
      }
      return null;
    });
    await _pumpHome(tester, api, directory);
    final controller = _controllerOf(tester);
    await _openEditor(tester, controller);
    await tester.tap(find.byKey(const Key('avatar-remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove avatar'));
    await tester.pump();
    final duringSync = tester.widget<FilledButton>(
      find.byKey(const Key('public-profile-save')),
    );
    expect(duringSync.onPressed, isNull);
    syncGate.complete(
      _settingsResponse(
        revision: 9,
        avatarKey: 'avatar_01',
        customAvatarPublic: false,
      ),
    );
    await _waitEditorReady(tester);
    expect(settingsGetCount, 2);
    final afterSync = tester.widget<FilledButton>(
      find.byKey(const Key('public-profile-save')),
    );
    expect(afterSync.onPressed, isNotNull);
  });

  testWidgets('pending cancellation with approved avatar never calls DELETE', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync(
      'pzd61-editor-pending',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    var deleteCalls = 0;
    var settingsGetCount = 0;
    final api = _api((method, path, body) async {
      if (path == '/v1/profile/me/public-settings' && method == 'GET') {
        settingsGetCount += 1;
        return _settingsResponse(
          revision: settingsGetCount == 1 ? 11 : 12,
          avatarKey: 'avatar_08',
          customAvatarPublic: true,
          customAvatarPending: true,
        );
      }
      if (path == '/v1/profile/me/avatar' && method == 'DELETE') {
        deleteCalls += 1;
        return const UatHttpResult(200, {'accepted': true});
      }
      return null;
    });
    await _pumpHome(tester, api, directory);
    final controller = _controllerOf(tester);
    await _openEditor(tester, controller);
    await tester.tap(find.byKey(const Key('avatar-remove')));
    await _pumpFrames(tester);
    expect(deleteCalls, 0);
    expect(find.textContaining('pending upload'), findsOneWidget);
  });

  testWidgets(
    'account switch during synchronization discards stale completion',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        'pzd61-editor-switch',
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final syncGate = Completer<UatHttpResult>();
      var settingsGetCount = 0;
      final api = _api((method, path, body) async {
        if (path == '/v1/profile/me/public-settings' && method == 'GET') {
          settingsGetCount += 1;
          if (settingsGetCount == 1) return _settingsResponse(revision: 3);
          return syncGate.future;
        }
        if (path == '/v1/profile/me/avatar' && method == 'PUT') {
          return const UatHttpResult(202, {
            'accepted': true,
            'public': false,
            'profileRevision': 4,
            'objectId': 'd84b3fe2-d75d-4cd2-b8cd-f8662449089a',
            'objectRevision': 2,
          });
        }
        return null;
      });
      await _pumpHome(tester, api, directory);
      final controller = _controllerOf(tester);
      await _openEditor(tester, controller);
      await tester.tap(find.byKey(const Key('avatar-gallery')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('avatar-preview-use')));
      await tester.pump();
      controller.invalidateAccountScopedPresentation(
        reason: 'account_transition',
      );
      controller.markAccountStateUpdated();
      syncGate.complete(
        _settingsResponse(revision: 4, customAvatarPending: true),
      );
      await _pumpFrames(tester);
      expect(find.byType(PublicProfileEditor), findsNothing);
    },
  );

  testWidgets('controls stay locked until avatar synchronization completes', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync(
      'pzd61-editor-sync-lock',
    );
    addTearDown(() => directory.deleteSync(recursive: true));
    final syncGate = Completer<UatHttpResult>();
    var settingsGetCount = 0;
    final api = _api((method, path, body) async {
      if (path == '/v1/profile/me/public-settings' && method == 'GET') {
        settingsGetCount += 1;
        if (settingsGetCount == 1) return _settingsResponse(revision: 3);
        return syncGate.future;
      }
      if (path == '/v1/profile/me/avatar' && method == 'PUT') {
        return const UatHttpResult(202, {
          'accepted': true,
          'public': false,
          'profileRevision': 4,
          'objectId': 'd84b3fe2-d75d-4cd2-b8cd-f8662449089a',
          'objectRevision': 2,
        });
      }
      return null;
    });
    await _pumpHome(tester, api, directory);
    final controller = _controllerOf(tester);
    await _openEditor(tester, controller);
    await tester.tap(find.byKey(const Key('avatar-gallery')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('avatar-preview-use')));
    await tester.pump();
    syncGate.complete(const UatHttpResult(503, {'error': 'AUTH_UNAVAILABLE'}));
    await _pumpFrames(tester);
    final saveButton = tester.widget<FilledButton>(
      find.byKey(const Key('public-profile-save')),
    );
    expect(saveButton.onPressed, isNotNull);
  });
}

Future<void> _openEditor(
  WidgetTester tester,
  TournamentController controller,
) async {
  final nav = Navigator.of(tester.element(find.byKey(const Key('nav-back'))));
  unawaited(
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => PublicProfileEditor(
          controller: controller,
          earned: [_earnedBadge()],
          picker: CallbackAvatarPicker(() async => _onePixelPng),
          uploadsEnabled: true,
        ),
      ),
    ),
  );
  await _pumpFrames(tester);
}

BadgeProgress _earnedBadge() {
  final definition = kBadgeCatalog.firstWhere(
    (badge) => badge.id == BadgeId.loyalty,
  );
  return BadgeProgress(
    definition: definition,
    earnedCount: 1,
    repeatable: true,
    provenance: BadgeProvenance.localGuest,
    verified: true,
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _waitEditorReady(WidgetTester tester) async {
  for (var i = 0; i < 80; i++) {
    await tester.pump(const Duration(milliseconds: 25));
    final finder = find.byKey(const Key('public-profile-save'));
    if (finder.evaluate().isEmpty) continue;
    final save = tester.widget<FilledButton>(finder);
    if (save.onPressed != null) return;
  }
}

UatHttpResult _settingsResponse({
  required int revision,
  String nickname = 'Ada',
  String avatarKey = 'avatar_01',
  bool customAvatarPending = false,
  bool customAvatarPublic = true,
}) {
  return UatHttpResult(200, {
    'publicId': '11111111-1111-4111-8111-111111111111',
    'nickname': nickname,
    'avatarKey': avatarKey,
    'profileRevision': revision,
    'showcase': <Object>[],
    'tournamentRecordsVisible': false,
    'visibilityTermsAccepted': true,
    'visibilityTermsApproved': true,
    'customAvatarPending': customAvatarPending,
    'customAvatarPublic': customAvatarPublic,
  });
}

TournamentController _controllerOf(WidgetTester tester) {
  return tester
      .widget<AppTopBannerHost>(find.byKey(const Key('tournament-status-host')))
      .controller;
}

UatApi _api(
  Future<UatHttpResult?> Function(String method, String path, Object? body)
  onRequest,
) {
  return _EditorScriptedApi((method, path, body) async {
    final custom = await onRequest(method, path, body);
    if (custom != null) return custom;
    if (path == '/v1/tournament/session' && method == 'POST') {
      return const UatHttpResult(201, {
        'playerId': '11111111-1111-4111-8111-111111111111',
        'sessionSecret': 'secret',
        'sessionId': 's1',
      });
    }
    if (path == '/v1/profile/me/personal-records' && method == 'GET') {
      return const UatHttpResult(200, {
        'records': <Object>[],
        'schemaReady': true,
      });
    }
    if (path == '/v1/profile/me/badges' || path == '/v1/tournament/me/badges') {
      return const UatHttpResult(200, {
        'playerScoped': true,
        'catalogVersion': 1,
        'badges': <Object>[],
      });
    }
    if (path == '/v1/tournament/claims/daily' && method == 'POST') {
      return const UatHttpResult(200, {
        'seriesId': '11111111-1111-4111-8111-111111111111',
        'originalUtcDate': '2026-11-19',
        'status': 'ACTIVE',
        'original': false,
        'writerGeneration': 1,
      });
    }
    if (path.startsWith('/v1/tournament/series/') && method == 'GET') {
      return const UatHttpResult(200, {
        'seriesId': '11111111-1111-4111-8111-111111111111',
        'status': 'ACTIVE',
        'boardRevision': 1,
      });
    }
    return const UatHttpResult(404, {'error': 'NOT_FOUND'});
  });
}

final class _EditorScriptedApi extends UatApi {
  _EditorScriptedApi(this.onRequest)
    : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

  final Future<UatHttpResult> Function(String method, String path, Object? body)
  onRequest;

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) =>
      onRequest('GET', path, null);

  @override
  Future<UatHttpResult> patch(String path) => onRequest('PATCH', path, null);

  @override
  Future<UatHttpResult> patchJson(String path, Object body) =>
      onRequest('PATCH', path, body);

  @override
  Future<UatHttpResult> delete(String path) => onRequest('DELETE', path, null);

  @override
  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) {
    sessionSecretOverride;
    return onRequest('POST', path, body);
  }

  @override
  Future<UatHttpResult> put(String path, [Object? body]) =>
      onRequest('PUT', path, body);

  @override
  Future<UatHttpResult> putBytes(String path, List<int> bytes) =>
      onRequest('PUT', path, {'byteLength': bytes.length});
}

Future<void> _pumpHome(
  WidgetTester tester,
  UatApi api,
  Directory directory,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = _MemStore()..token = 'v' * 64;
  final sessionAuth = GuestAuthClient(
    origin: 'https://staging.puzzle-duel.app',
    credentials: store,
  );
  sessionAuth.debugSeedAccess(
    GuestAccess.parse(
      accessToken: _jwt(sub: '11111111-1111-4111-8111-111111111111'),
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
  await tester.pumpWidget(
    TournamentUatApp(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer verified',
        playerLabel: 'editor',
      ),
      api: api,
      stateDirectory: directory,
      locale: const Locale('en'),
      sessionAuth: sessionAuth,
    ),
  );
  await _pumpFrames(tester);
  await tester.tap(find.byKey(const Key('profile')));
  await _pumpFrames(tester);
}
