import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/platform_provider_sign_in.dart';
import 'package:puzzle_duel_mobile/tournament/provider_sign_in.dart';

void main() {
  const raw = 'abcdefghijklmnopqrstuvwxyz0123456789ABCDEFG';

  test('Apple authorization nonce is SHA-256 hex of the raw challenge nonce', () {
    final digest = PlatformProviderSignIn.appleAuthorizationNonce(raw);
    expect(digest, sha256.convert(utf8.encode(raw)).toString());
    expect(digest, isNot(raw));
    expect(digest, hasLength(64));
    expect(digest, matches(RegExp(r'^[a-f0-9]{64}$')));
  });

  test('Apple authorization nonce rejects an empty challenge nonce', () {
    expect(
      () => PlatformProviderSignIn.appleAuthorizationNonce(''),
      throwsA(
        isA<ProviderSignInException>().having(
          (error) => error.code,
          'code',
          'INVALID_PROVIDER_CHALLENGE',
        ),
      ),
    );
  });

  test('Apple adapter hashes for the SDK; Google adapter keeps the raw nonce', () {
    final source = File(
      'lib/tournament/platform_provider_sign_in.dart',
    ).readAsStringSync();
    expect(source, contains('nonce: appleAuthorizationNonce(nonce)'));
    expect(source, isNot(contains('nonce: nonce,\n      ).timeout')));
    expect(source, contains('await _prepareGoogleWithNonce(nonce);'));
    expect(source, contains('nonce: nonce,'));
  });

  test('continue/login keep the original raw challenge nonce', () {
    final coordinator = File(
      'lib/tournament/auth_coordinator.dart',
    ).readAsStringSync();
    expect(coordinator, contains('nonce: challenge.nonce'));
    expect(coordinator, isNot(contains('appleAuthorizationNonce')));
  });
}
