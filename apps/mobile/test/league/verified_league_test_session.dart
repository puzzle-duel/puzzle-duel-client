import 'dart:convert';

import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';

const _playerId = '11111111-1111-4111-8111-111111111111';

String _verifiedJwt() {
  final header = base64Url
      .encode(utf8.encode(jsonEncode({'alg': 'none'})))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'iss': 'https://staging.puzzle-duel.app',
            'aud': 'puzzle-duel-api',
            'sub': _playerId,
            'account_type': 'verified',
            'fid': 'test-fid',
          }),
        ),
      )
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

final class _MemStore implements GuestCredentialStore {
  String? token;
  String? rotationId;
  String? pendingLink;
  String? identityBinding;
  String? vaultJournal;

  @override
  Future<String?> readRefreshToken() async => token;
  @override
  Future<void> writeRefreshToken(String value) async => token = value;
  @override
  Future<void> clearRefreshToken() async => token = null;
  @override
  Future<String?> readPendingRotationId() async => rotationId;
  @override
  Future<void> writePendingRotationId(String id) async => rotationId = id;
  @override
  Future<void> clearPendingRotationId() async => rotationId = null;
  @override
  Future<String?> readPendingLinkProvider() async => pendingLink;
  @override
  Future<void> writePendingLinkProvider(String provider) async {
    pendingLink = provider;
  }

  @override
  Future<void> clearPendingLinkProvider() async => pendingLink = null;
  @override
  Future<String?> readIdentityBinding() async => identityBinding;
  @override
  Future<void> writeIdentityBinding(String encoded) async {
    identityBinding = encoded;
  }

  @override
  Future<void> clearIdentityBinding() async => identityBinding = null;
  @override
  Future<String?> readVaultJournal() async => vaultJournal;
  @override
  Future<void> writeVaultJournal(String encoded) async {
    vaultJournal = encoded;
  }

  @override
  Future<void> clearVaultJournal() async {
    vaultJournal = null;
  }
}

GuestAuthClient verifiedLeagueTestSession() {
  final session = GuestAuthClient(
    origin: 'https://staging.puzzle-duel.app',
    credentials: _MemStore(),
  );
  session.debugSeedAccess(
    GuestAccess.parse(
      accessToken: _verifiedJwt(),
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
  return session;
}
