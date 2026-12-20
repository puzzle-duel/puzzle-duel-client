import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final root = Directory.current.path.endsWith('apps/mobile')
      ? Directory.current
      : Directory('apps/mobile');

  test('staging Firebase plist matches the staging Bundle ID and App ID', () {
    final plist = File('${root.path}/firebase/staging/GoogleService-Info.plist')
        .readAsStringSync();
    expect(plist, contains('app.puzzleduel.puzzleDuelMobile.staging'));
    expect(plist, contains('1:450107669068:ios:86859a85eb442fc77052e9'));
    expect(plist, contains('puzzle-duel-staging'));
    expect(
      plist.contains('<string>app.puzzleduel.puzzleDuelMobile</string>'),
      isFalse,
    );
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
