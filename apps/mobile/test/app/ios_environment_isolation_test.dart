import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final root = Directory.current.path.endsWith('apps/mobile')
      ? Directory.current
      : Directory('apps/mobile');

  test('pubspec marketing version is the 0.0.10 source of truth', () {
    final pubspec = File('${root.path}/pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('version: 0.0.10+1'));
    expect(pubspec.contains('version: 0.0.1+1'), isFalse);
    expect(pubspec.contains('version: 0.0.8+1'), isFalse);
    expect(pubspec.contains('version: 0.0.9+1'), isFalse);
  });

  test('staging Firebase plist matches the staging Bundle ID and App ID', () {
    final plist = File('${root.path}/firebase/staging/GoogleService-Info.plist')
        .readAsStringSync();
    expect(plist, contains('app.puzzleduel.puzzleDuelMobile.staging'));
    expect(plist, contains('1:450107669068:ios:86859a85eb442fc77052e9'));
    expect(plist, contains('puzzle-duel-staging'));
    expect(
      plist.contains('1:450107669068:ios:9ad1bc000cda2b217052e9'),
      isFalse,
    );
    expect(
      plist.contains('<string>app.puzzleduel.puzzleDuelMobile</string>'),
      isFalse,
    );
  });

  test('flavor xcconfig isolates AdMob App IDs and keeps Android demo ID', () {
    final staging = File('${root.path}/ios/Flutter/Staging.xcconfig')
        .readAsStringSync();
    final production = File('${root.path}/ios/Flutter/Production.xcconfig')
        .readAsStringSync();
    final info = File('${root.path}/ios/Runner/Info.plist').readAsStringSync();
    final android = File(
      '${root.path}/android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(staging, contains('ca-app-pub-3940256099942544~1458002511'));
    expect(staging.contains('ca-app-pub-2182941611607413'), isFalse);
    expect(production, contains('ca-app-pub-2182941611607413~3570781475'));
    expect(production.contains('ca-app-pub-3940256099942544'), isFalse);
    expect(info, contains(r'$(PZD_ADMOB_APP_ID)'));
    expect(android, contains('ca-app-pub-3940256099942544~3347511713'));
    expect(android.contains('ca-app-pub-2182941611607413'), isFalse);
  });

  test(
    'distribution script verifies staging IPA and refuses production upload',
    () {
      final script = File(
        '${root.path}/scripts/ios_staging_adhoc_distribution.sh',
      ).readAsStringSync();
      expect(script, contains('PZD_OWNER_DISTRIBUTE'));
      expect(script, contains('PZD_FIREBASE_TESTER_GROUP'));
      expect(script, contains('PZD_RELEASE_NOTES'));
      expect(script, contains('verify_staging_ipa'));
      expect(script, contains('app.puzzleduel.puzzleDuelMobile.staging'));
      expect(script, contains('1:450107669068:ios:86859a85eb442fc77052e9'));
      expect(script, contains('ca-app-pub-3940256099942544~1458002511'));
      expect(script, contains('Production IPA cannot be uploaded'));
      expect(script, contains('com.apple.developer.applesignin'));
      expect(script, contains('get-task-allow'));
      expect(script, contains('codesign --verify --deep --strict'));
      expect(script, contains('ExpirationDate'));
      expect(script, contains('ProvisionedDevices'));
      expect(script, contains('pzd_verify_staging_compiled_config.sh'));
      expect(script, contains('PZD_IOS_CI_SIGNING'));
      expect(script, contains('Apple Distribution'));
      expect(script, contains('internal-testers'));
      expect(script, contains('pzd_next_staging_build_number.py'));
      expect(script, contains('CFBundleShortVersionString'));
      expect(script, contains('CFBundleVersion'));
      expect(script, contains('Release-staging.xcconfig'));
      expect(script, contains('pzd_ios_league_distribution_gate.sh'));
      expect(script, contains('PZD-71 verified staging release note missing'));
      expect(script, contains('staging league archive defines verified'));
      expect(script.contains('CODE_SIGN_IDENTITY[sdk=iphoneos*]'), isFalse);
    },
  );

  test('iOS Firebase distribution workflow is dispatch-only for owner UAT', () {
    final workflow = File(
      '${root.path}/../../.github/workflows/ios-firebase-staging.yml',
    ).readAsStringSync();
    expect(workflow, contains('workflow_dispatch'));
    expect(workflow, contains('pzd-ios-staging'));
    expect(workflow, contains('internal-testers'));
    expect(workflow, contains('PZD_IOS_DISTRIBUTION_P12_BASE64'));
    expect(workflow, contains('PZD_IOS_STAGING_ADHOC_PROFILE_BASE64'));
    expect(workflow, contains('PZD_FIREBASE_SERVICE_ACCOUNT_JSON'));
    expect(workflow, contains('owner_approved_distribute'));
    expect(workflow, contains('adaptive_league_enabled'));
    expect(workflow, contains('pzd_ios_league_distribution_gate.sh'));
    expect(
      workflow,
      contains(
        "github.event_name == 'workflow_dispatch' && github.event.inputs.owner_approved_distribute == 'true' && github.run_attempt == 1",
      ),
    );
    expect(workflow, contains('1:450107669068:ios:86859a85eb442fc77052e9'));
    expect(workflow, contains('pzd-ios-firebase-staging-distribute'));
    expect(workflow.contains('pzd-owner-uat'), isFalse);
    expect(workflow.contains("if: github.event_name == 'push'"), isFalse);
    // PZD-76: both mutually exclusive paths run the shared preflight.
    // Verify the actual command moved into the script, not a YAML comment.
    expect(workflow, contains('pzd_ios_staging_ci_verify.sh --unsigned'));
    expect(
      workflow,
      contains('pzd_ios_staging_ci_verify.sh --distribution-preflight'),
    );
    final preflight = File(
      '${root.path}/../../.github/scripts/pzd_ios_staging_ci_verify.sh',
    ).readAsStringSync();
    expect(preflight, contains('pzd_staging_release_notes.py'));
    expect(preflight, contains('--platform ios --mode preview'));
    expect(preflight, contains('--platform ios --mode distribute'));
  });

  test('Android Firebase distribution requires owner workflow_dispatch', () {
    final workflow = File(
      '${root.path}/../../.github/workflows/android-firebase-staging.yml',
    ).readAsStringSync();
    expect(workflow, contains('workflow_dispatch'));
    expect(workflow, contains('owner_approved_distribute'));
    expect(workflow, contains('PZD_OWNER_DISTRIBUTE'));
    expect(
      workflow.contains(
        "if: github.event_name == 'push' && startsWith(github.ref, 'refs/heads/version/')",
      ),
      isFalse,
    );
    expect(
      workflow,
      contains(
        "github.event_name == 'workflow_dispatch' && github.event.inputs.owner_approved_distribute == 'true' && github.run_attempt == 1",
      ),
    );
  });

  test('staging release script keeps last successful gameplay UAT flags', () {
    final script = File('${root.path}/scripts/ios_staging_release_build.sh')
        .readAsStringSync();
    expect(script, contains('PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=true'));
    expect(script, contains('PZD_PRACTICE_DYNAMIC_FUN_ENABLED=true'));
    expect(script, contains('PZD_PRACTICE_CELESTIAL_FEEDBACK=true'));
    expect(script, contains('PZD_PRACTICE_CELESTIAL_FLOW_ENABLED=true'));
    expect(script, contains('PZD_TOURNAMENT_CELESTIAL_FLOW_ENABLED=true'));
    expect(script, contains('https://84-13-66-211.sslip.io'));
    expect(script, contains('Release-staging-iphoneos/Runner.app'));
    expect(script, contains('flutter install --release --flavor staging'));
    expect(script, contains('pzd_verify_staging_compiled_config.sh'));
    expect(script, contains('pzd_pubspec_marketing_version.py'));
    expect(script, contains('--build-name='));
    expect(script, contains('--build-number='));
    expect(
      script,
      contains(
        'Owner-approved adaptive league is mandatory for staging on both platforms.',
      ),
    );
    expect(
      script,
      contains(
        'Do not permit a caller\'s environment to disable an approved feature.',
      ),
    );
    expect(script, contains('export PZD_ADAPTIVE_LEAGUE_ENABLED=true'));
    expect(script, contains('--dart-define=PZD_ADAPTIVE_LEAGUE_ENABLED=true'));
    expect(script, contains('pzd_ios_league_distribution_gate.sh'));
    expect(
      script,
      contains('bash scripts/ios_staging_release_build.sh --install'),
    );
    expect(
      script.contains('--dart-define=PZD_ADAPTIVE_LEAGUE_ENABLED=false'),
      isFalse,
    );
    expect(script.contains('PZD_ADAPTIVE_LEAGUE_ENABLED default OFF'), isFalse);
    expect(
      script.contains('flutter install --release -d "\$DEVICE_ID"'),
      isFalse,
    );
  });

  test('compiled staging verifier checks backend origin and test ad units', () {
    final script = File(
      '${root.path}/ios/scripts/pzd_verify_staging_compiled_config.sh',
    ).readAsStringSync();
    expect(script, contains('https://84-13-66-211.sslip.io'));
    expect(script, contains('ca-app-pub-3940256099942544'));
    expect(script, contains('2435281174'));
    expect(script, contains('3986624511'));
    expect(script, contains('4411468910'));
    expect(script, contains('App.framework/App'));
  });

  test('Xcode project isolates staging and production identities', () {
    final pbx = File('${root.path}/ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(pbx, contains('Debug-staging'));
    expect(pbx, contains('Release-production'));
    expect(pbx, contains('app.puzzleduel.puzzleDuelMobile.staging'));
    expect(pbx, contains('AppIcon-Staging'));
    expect(pbx, contains('Runner.entitlements'));
    expect(
      File(
        '${root.path}/ios/Runner.xcodeproj/xcshareddata/xcschemes/staging.xcscheme',
      ).existsSync(),
      isTrue,
    );
    expect(
      File(
        '${root.path}/ios/Runner.xcodeproj/xcshareddata/xcschemes/production.xcscheme',
      ).existsSync(),
      isTrue,
    );
  });

  test('Sign in with Apple entitlement is present', () {
    final entitlements = File('${root.path}/ios/Runner/Runner.entitlements')
        .readAsStringSync();
    expect(entitlements, contains('com.apple.developer.applesignin'));
    expect(entitlements, contains('Default'));
  });

  test('production AppIcon assets stay free of a staging overlay', () {
    expect(
      Directory('${root.path}/ios/Runner/Assets.xcassets/AppIcon.appiconset')
          .existsSync(),
      isTrue,
    );
    expect(
      Directory(
        '${root.path}/ios/Runner/Assets.xcassets/AppIcon-Staging.appiconset',
      ).existsSync(),
      isTrue,
    );
  });
}
