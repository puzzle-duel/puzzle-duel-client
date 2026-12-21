import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:puzzle_duel_mobile/tournament/provider_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Native Apple / Google adapters. Requires owner-supplied OAuth client IDs via
/// `--dart-define`. Never embeds secrets. Firebase Auth is not used.
///
/// Google uses `google_sign_in` 7.x so the backend-issued challenge [nonce] is
/// passed into the native ID-token request (InitParameters.nonce). Apple
/// `sign_in_with_apple` 6.1.4 forwards the Dart nonce unchanged into
/// `ASAuthorizationOpenIDRequest.nonce`; Apple copies that value into the
/// identity token. Backend PZD-26 verifies SHA-256 of the raw challenge nonce,
/// so this adapter sends the hex digest to Apple and the coordinator keeps the
/// raw nonce for continue/login/link.
final class PlatformProviderSignIn implements ProviderSignInPort {
  PlatformProviderSignIn({
    String? googleServerClientId,
    String? googleIosClientId,
  }) : _googleServerClientId =
           googleServerClientId ??
           const String.fromEnvironment('PZD_GOOGLE_SERVER_CLIENT_ID'),
       _googleIosClientId =
           googleIosClientId ??
           const String.fromEnvironment('PZD_GOOGLE_IOS_CLIENT_ID');

  final String _googleServerClientId;
  final String _googleIosClientId;
  var _googleBaseInitialized = false;

  /// SHA-256 hex of the server challenge nonce for the Apple authorization
  /// request. Never log [rawChallengeNonce] or the digest.
  static String appleAuthorizationNonce(String rawChallengeNonce) {
    if (rawChallengeNonce.isEmpty) {
      throw const ProviderSignInException('INVALID_PROVIDER_CHALLENGE');
    }
    return sha256.convert(utf8.encode(rawChallengeNonce)).toString();
  }

  @override
  Future<ProviderAssertion> signIn({
    required AuthProviderKind provider,
    required String nonce,
  }) async {
    if (nonce.isEmpty) {
      throw const ProviderSignInException('INVALID_PROVIDER_CHALLENGE');
    }
    return switch (provider) {
      AuthProviderKind.apple => _apple(nonce),
      AuthProviderKind.google => _google(nonce),
    };
  }

  Future<ProviderAssertion> _apple(String nonce) async {
    // Android Apple Sign-In needs a Services ID / browser callback that the
    // owner must configure separately. Until then, fail closed on Android.
    if (!kIsWeb && Platform.isAndroid) {
      throw const ProviderSignInException(
        'PROVIDER_SIGN_IN_UNAVAILABLE',
        cancelReason: ProviderSignInCancelReason.unavailable,
      );
    }
    try {
      final available = await SignInWithApple.isAvailable();
      if (!available) {
        throw const ProviderSignInException(
          'PROVIDER_SIGN_IN_UNAVAILABLE',
          cancelReason: ProviderSignInCancelReason.unavailable,
        );
      }
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: appleAuthorizationNonce(nonce),
      ).timeout(const Duration(seconds: 90));
      // Apple may omit email/name after the first authorization, and Hide My
      // Email is a private relay address. Identity is the backend-verified
      // subject in the identity token; never treat email as an account key.
      final token = credential.identityToken;
      if (token == null || token.isEmpty) {
        throw const ProviderSignInException('INVALID_PROVIDER_ASSERTION');
      }
      return ProviderAssertion(
        provider: AuthProviderKind.apple,
        idToken: token,
      );
    } on TimeoutException {
      throw const ProviderSignInException(
        'PROVIDER_SIGN_IN_UNAVAILABLE',
        cancelReason: ProviderSignInCancelReason.failed,
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        throw const ProviderSignInException(
          'PROVIDER_SIGN_IN_CANCELLED',
          cancelReason: ProviderSignInCancelReason.userCancelled,
        );
      }
      throw const ProviderSignInException(
        'PROVIDER_SIGN_IN_UNAVAILABLE',
        cancelReason: ProviderSignInCancelReason.failed,
      );
    } on SignInWithAppleNotSupportedException {
      throw const ProviderSignInException(
        'PROVIDER_SIGN_IN_UNAVAILABLE',
        cancelReason: ProviderSignInCancelReason.unavailable,
      );
    }
  }

  Future<ProviderAssertion> _google(String nonce) async {
    if (_googleServerClientId.isEmpty) {
      throw const ProviderSignInException(
        'PROVIDER_CONFIG_MISSING',
        cancelReason: ProviderSignInCancelReason.unavailable,
      );
    }
    try {
      await _prepareGoogleWithNonce(nonce);
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['openid', 'email'],
      );
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const ProviderSignInException('INVALID_PROVIDER_ASSERTION');
      }
      return ProviderAssertion(
        provider: AuthProviderKind.google,
        idToken: token,
      );
    } on ProviderSignInException {
      rethrow;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const ProviderSignInException(
          'PROVIDER_SIGN_IN_CANCELLED',
          cancelReason: ProviderSignInCancelReason.userCancelled,
        );
      }
      throw const ProviderSignInException(
        'PROVIDER_SIGN_IN_UNAVAILABLE',
        cancelReason: ProviderSignInCancelReason.failed,
      );
    } catch (_) {
      throw const ProviderSignInException(
        'PROVIDER_SIGN_IN_UNAVAILABLE',
        cancelReason: ProviderSignInCancelReason.failed,
      );
    }
  }

  /// Each challenge has a unique nonce. High-level [GoogleSignIn.initialize]
  /// may only run once; subsequent challenges overwrite the iOS plugin's
  /// stored `_nonce` via [GoogleSignInPlatform.init] so authenticate uses the
  /// latest server challenge. Source-verified path into GoogleSignIn 10.x /
  /// AppAuth request `nonce` is documented in
  /// `docs/staging/PZD-27-GOOGLE-NONCE-SOURCE-TRACE.md`. Does not fabricate
  /// token claims; physical-device signed claim remains NOT_RUN until UAT.
  Future<void> _prepareGoogleWithNonce(String nonce) async {
    final clientId = _googleIosClientId.isEmpty ? null : _googleIosClientId;
    if (!_googleBaseInitialized) {
      await GoogleSignIn.instance.initialize(
        clientId: clientId,
        serverClientId: _googleServerClientId,
        nonce: nonce,
      );
      _googleBaseInitialized = true;
      return;
    }
    await GoogleSignInPlatform.instance.init(
      InitParameters(
        clientId: clientId,
        serverClientId: _googleServerClientId,
        nonce: nonce,
      ),
    );
  }
}
