import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/app/app_environment.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';

void main() {
  test('iOS staging requires staging backend URL', () {
    expect(
      AppEnvironmentGuard.validateStartup(
        isIos: true,
        environment: PzdAppEnvironment.staging,
        stagingBaseUrl: 'https://84-13-66-211.sslip.io',
      ),
      isNull,
    );
    expect(
      AppEnvironmentGuard.validateStartup(
        isIos: true,
        environment: PzdAppEnvironment.staging,
        stagingBaseUrl: '',
      ),
      'STAGING_BASE_URL_MISSING',
    );
  });

  test('iOS production rejects staging backend and missing production URL', () {
    expect(
      AppEnvironmentGuard.validateStartup(
        isIos: true,
        environment: PzdAppEnvironment.production,
        stagingBaseUrl: 'https://84-13-66-211.sslip.io',
      ),
      'PRODUCTION_STAGING_BACKEND_FORBIDDEN',
    );
    expect(
      AppEnvironmentGuard.validateStartup(
        isIos: true,
        environment: PzdAppEnvironment.production,
        stagingBaseUrl: '',
      ),
      'PRODUCTION_BASE_URL_MISSING',
    );
  });

  test('iOS without PZD_APP_ENV fails closed', () {
    expect(
      AppEnvironmentGuard.validateStartup(
        isIos: true,
        environment: PzdAppEnvironment.unspecified,
        stagingBaseUrl: 'https://84-13-66-211.sslip.io',
      ),
      'APP_ENV_MISSING',
    );
  });

  test('Android keeps existing staging URL contract', () {
    expect(
      AppEnvironmentGuard.validateStartup(
        isIos: false,
        environment: PzdAppEnvironment.unspecified,
        stagingBaseUrl: 'https://84-13-66-211.sslip.io',
      ),
      isNull,
    );
  });

  test('production diagnostic policy hides UAT controls', () {
    final policy = DiagnosticPolicy.forEnvironment(
      DiagnosticEnvironment.production,
    );
    expect(policy.manualReportEnabled, isFalse);
  });
}
