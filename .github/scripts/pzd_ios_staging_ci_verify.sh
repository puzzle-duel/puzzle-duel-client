#!/usr/bin/env bash
# PZD-76: shared secret-free quality gate. Only the verify-only path performs
# an unsigned native build. The approved distribution path validates its
# actual signed IPA using the existing Ad Hoc distribution script.
set -euo pipefail
case "${1:-}" in
  --unsigned|--distribution-preflight) mode="$1" ;;
  *) echo "Usage: bash $0 --unsigned|--distribution-preflight" >&2; exit 2 ;;
esac
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT/apps/mobile"

# Reject wrong refs/checkout/group before loading Firebase/signing secrets.
if [ "$mode" = "--distribution-preflight" ]; then
  test "${GITHUB_EVENT_NAME:-}" = "workflow_dispatch"
  test "${GITHUB_RUN_ATTEMPT:-}" = "1"
  test "${PZD_OWNER_DISTRIBUTE:-0}" = "1"
  test "${PZD_IOS_CI_SIGNING:-0}" = "1"
  test "${PZD_FIREBASE_TESTER_GROUP:-}" = "internal-testers"
  MARKETING_VERSION="$(python3 scripts/pzd_pubspec_marketing_version.py)"
  test "${GITHUB_REF:-}" = "refs/heads/version/$MARKETING_VERSION"
  test "${GITHUB_SHA:-}" = "$(git -C "$ROOT" rev-parse HEAD)"
  bash scripts/pzd_ios_staging_distribution_gate.sh
  # Validate the exact release manifest and ancestry before secrets are loaded.
  # The actual version/build and notes are allocated by the signed script.
  NOTES="$(python3 scripts/pzd_staging_release_notes.py --version "$MARKETING_VERSION" --build 1 --platform ios --mode distribute)"
  printf '%s\n' "$NOTES" | grep -Eq '^PZD-(71|78) — ' || { echo "BLOCKED: verified staging league release note missing" >&2; exit 1; }
  printf '%s\n' "$NOTES" | grep -q '^PZD-79 — ' || { echo "BLOCKED: PZD-79 verified staging release note missing" >&2; exit 1; }
fi

flutter pub get --enforce-lockfile
python3 scripts/test_pzd_staging_version.py
python3 scripts/test_pzd_release_notes.py
python3 scripts/test_pzd_ios_staging_distribution_gate.py
flutter analyze
flutter test test/app/ios_environment_isolation_test.dart test/advertising/pzd_ad_foundation_test.dart
MARKETING_VERSION="$(python3 scripts/pzd_pubspec_marketing_version.py)"
python3 scripts/pzd_staging_release_notes.py --version "$MARKETING_VERSION" --build 1 --platform ios --mode preview
python3 "$ROOT/.github/scripts/test_pzd_ios_staging_single_runner.py"
grep -q 'PZD_IOS_CI_SIGNING' scripts/ios_staging_release_build.sh
grep -q 'internal-testers' ../../.github/workflows/ios-firebase-staging.yml
grep -q 'pzd_next_staging_build_number.py' scripts/ios_staging_adhoc_distribution.sh
test "$PZD_FIREBASE_IOS_APP_ID" = "1:450107669068:ios:86859a85eb442fc77052e9"

if [ "$mode" = "--unsigned" ]; then
  flutter build ios --release --no-codesign --flavor staging \
    --build-name="$MARKETING_VERSION" \
    --build-number=1 \
    --dart-define=PZD_APP_ENV=staging \
    --dart-define=PZD_STAGING_BASE_URL=https://84-13-66-211.sslip.io \
    --dart-define=PZD_FIREBASE_CONFIGURED=true \
    --dart-define=PZD_DIAGNOSTIC_ENV=staging \
    --dart-define=PZD_STAGING_DIAGNOSTICS=true \
    --dart-define=PZD_PUBLIC_PROFILE_ENABLED=true \
    --dart-define=PZD_PLAYER_PROGRESSION_ENABLED=true \
    --dart-define=PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=true \
    --dart-define=PZD_PRACTICE_DYNAMIC_FUN_ENABLED=true \
    --dart-define=PZD_PRACTICE_CELESTIAL_FEEDBACK=true \
    --dart-define=PZD_PRACTICE_CELESTIAL_FLOW_ENABLED=true \
    --dart-define=PZD_TOURNAMENT_CELESTIAL_FLOW_ENABLED=true \
    --dart-define=PZD_TEST_ADS=true
  APP=build/ios/Release-staging-iphoneos/Runner.app
  test -d "$APP" || APP=build/ios/iphoneos/Runner.app
  /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist" | grep -qx app.puzzleduel.puzzleDuelMobile.staging
  /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist" | grep -qx "$MARKETING_VERSION"
  /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist" | grep -qx 1
  bash ios/scripts/pzd_verify_staging_compiled_config.sh "$APP"
fi
