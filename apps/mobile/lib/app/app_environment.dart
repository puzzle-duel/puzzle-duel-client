import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Compile-time iOS staging/production isolation. Android keeps the existing
/// unflavored staging/production dart-define contract.
enum PzdAppEnvironment { staging, production, unspecified }

final class AppEnvironmentGuard {
  const AppEnvironmentGuard._();

  static const stagingBundleId = 'app.puzzleduel.puzzleDuelMobile.staging';
  static const productionBundleId = 'app.puzzleduel.puzzleDuelMobile';
  static const stagingFirebaseAppId =
      '1:450107669068:ios:86859a85eb442fc77052e9';
  static const stagingFirebaseProjectId = 'puzzle-duel-staging';

  static PzdAppEnvironment parse(String raw) {
    switch (raw.trim()) {
      case 'staging':
        return PzdAppEnvironment.staging;
      case 'production':
        return PzdAppEnvironment.production;
      default:
        return PzdAppEnvironment.unspecified;
    }
  }

  static PzdAppEnvironment fromBuild() =>
      parse(const String.fromEnvironment('PZD_APP_ENV'));

  /// Returns a fail-closed startup error code, or null when the combination is
  /// allowed. Does not invent a production backend URL.
  static String? validateStartup({
    required bool isIos,
    required PzdAppEnvironment environment,
    required String stagingBaseUrl,
  }) {
    final staging = stagingBaseUrl.trim();
    if (!isIos) {
      return staging.isEmpty ? 'STAGING_BASE_URL_MISSING' : null;
    }
    switch (environment) {
      case PzdAppEnvironment.unspecified:
        return 'APP_ENV_MISSING';
      case PzdAppEnvironment.staging:
        return staging.isEmpty ? 'STAGING_BASE_URL_MISSING' : null;
      case PzdAppEnvironment.production:
        if (staging.isNotEmpty) {
          return 'PRODUCTION_STAGING_BACKEND_FORBIDDEN';
        }
        // Production transport is not defined in this repository.
        return 'PRODUCTION_BASE_URL_MISSING';
    }
  }

  static String? validateStartupFromBuild() {
    return validateStartup(
      isIos: !kIsWeb && Platform.isIOS,
      environment: fromBuild(),
      stagingBaseUrl: const String.fromEnvironment('PZD_STAGING_BASE_URL'),
    );
  }
}
