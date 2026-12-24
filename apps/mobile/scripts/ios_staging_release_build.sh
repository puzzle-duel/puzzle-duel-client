#!/usr/bin/env bash
# Canonical signed iOS staging release build. Does not uninstall or distribute.
# Pass --install to install the signed release on the recorded iPhone.
# Requires trusted HTTPS /healthz HTTP 200. Staging flavor + Bundle ID isolation.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DEVICE_ID="${PZD_IOS_DEVICE_ID:-00008160-001C5C993E80000A}"
INSTALL_AFTER_BUILD=0
if [ "${1:-}" = "--install" ]; then
  INSTALL_AFTER_BUILD=1
fi
export PZD_STAGING_BASE_URL="${PZD_STAGING_BASE_URL:-https://84-13-66-211.sslip.io}"
GOOGLE_SERVER_CLIENT_ID="${PZD_GOOGLE_SERVER_CLIENT_ID:-450107669068-a4l8vrgas78rqdm8aou7kvnhsldkafbi.apps.googleusercontent.com}"
GOOGLE_IOS_CLIENT_ID="${PZD_GOOGLE_IOS_CLIENT_ID:-450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse.apps.googleusercontent.com}"
STAGING_BUNDLE='app.puzzleduel.puzzleDuelMobile.staging'
PRODUCTION_BUNDLE='app.puzzleduel.puzzleDuelMobile'

case "$PZD_STAGING_BASE_URL" in
  https://*) ;;
  *) echo "HTTPS staging origin required: $PZD_STAGING_BASE_URL" >&2; exit 1 ;;
esac
test "$PZD_STAGING_BASE_URL" = "https://84-13-66-211.sslip.io" || {
  echo "staging transport must remain https://84-13-66-211.sslip.io" >&2
  exit 1
}

bash "$ROOT/scripts/pzd_ios_league_distribution_gate.sh"

echo "== Trusted HTTPS /healthz preflight =="
code="$(curl -sS -o /tmp/pzd-healthz.json -w '%{http_code}' --connect-timeout 5 --max-time 15 \
  "${PZD_STAGING_BASE_URL%/}/healthz")"
test "$code" = 200 || {
  echo "healthz failed HTTP $code" >&2
  cat /tmp/pzd-healthz.json || true
  exit 1
}
echo "healthz HTTP 200 at $PZD_STAGING_BASE_URL"

echo "== Google OAuth client IDs (must remain unchanged) =="
test "$GOOGLE_SERVER_CLIENT_ID" = "450107669068-a4l8vrgas78rqdm8aou7kvnhsldkafbi.apps.googleusercontent.com"
test "$GOOGLE_IOS_CLIENT_ID" = "450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse.apps.googleusercontent.com"

echo "== flutter pub get =="
flutter pub get --enforce-lockfile

echo "== resolve staging marketing version and build number =="
MARKETING_VERSION="${PZD_STAGING_MARKETING_VERSION:-$(python3 "$ROOT/scripts/pzd_pubspec_marketing_version.py")}"
PUBSPEC_MARKETING="$(python3 "$ROOT/scripts/pzd_pubspec_marketing_version.py")"
test "$MARKETING_VERSION" = "$PUBSPEC_MARKETING" || {
  echo "marketing version $MARKETING_VERSION does not match pubspec $PUBSPEC_MARKETING" >&2
  exit 1
}
BUILD_NUMBER="${PZD_STAGING_BUILD_NUMBER:-$(python3 "$ROOT/scripts/pzd_pubspec_marketing_version.py" --fallback-build)}"
test -n "$MARKETING_VERSION" && test -n "$BUILD_NUMBER"
echo "staging version=$MARKETING_VERSION build=$BUILD_NUMBER"

echo "== iOS staging flavor release compile =="
# Last successful physical UAT recipe:
# Combo Friendly / Dynamic Fun / Celestial Feedback default ON on staging.
# Practice Celestial Flow and Tournament Celestial Flow default OFF and must
# be passed explicitly. Do not uninstall the existing production-bundle app.
# CI Ad Hoc export compiles unsigned here; archive/export later signs with
# Apple Distribution only. Local device UAT keeps the signed Development build.
BUILD_ARGS=(--release --flavor staging)
if [ "${PZD_IOS_CI_SIGNING:-0}" = "1" ]; then
  BUILD_ARGS+=(--no-codesign)
  echo "CI signing mode: compile without Apple Development certificate"
fi
# Staging-only interstitial UAT seed. Default OFF. Isolated advertising-uat-seed9 ledger.
SEED_DEFINE=()
if [ "${PZD_AD_UAT_SEED_COMPLETED_GAMES:-}" = "9" ]; then
  SEED_DEFINE=(--dart-define=PZD_AD_UAT_SEED_COMPLETED_GAMES=9)
  echo "staging-only 9-game interstitial UAT seed enabled"
fi
# Staging-only opt-in. Default OFF. CI signing requires the dedicated owner-approved dispatch gate.
LEAGUE_DEFINE=()
if [ "${PZD_ADAPTIVE_LEAGUE_ENABLED:-false}" = "true" ]; then
  LEAGUE_DEFINE=(--dart-define=PZD_ADAPTIVE_LEAGUE_ENABLED=true)
  echo "staging-only adaptive league opt-in"
else
  echo "PZD_ADAPTIVE_LEAGUE_ENABLED default OFF"
fi
flutter build ios "${BUILD_ARGS[@]}" \
  --build-name="$MARKETING_VERSION" \
  --build-number="$BUILD_NUMBER" \
  --dart-define=PZD_APP_ENV=staging \
  --dart-define=PZD_STAGING_BASE_URL="$PZD_STAGING_BASE_URL" \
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
  --dart-define=PZD_GOOGLE_SERVER_CLIENT_ID="$GOOGLE_SERVER_CLIENT_ID" \
  --dart-define=PZD_GOOGLE_IOS_CLIENT_ID="$GOOGLE_IOS_CLIENT_ID" \
  --dart-define=PZD_TEST_ADS=true \
  "${SEED_DEFINE[@]}" \
  "${LEAGUE_DEFINE[@]}"

# Prefer the flavor-specific product. build/ios/iphoneos/Runner.app can be a
# leftover production package from an earlier unflavored or production build.
APP=""
for candidate in \
  "build/ios/Release-staging-iphoneos/Runner.app" \
  "build/ios/iphoneos/Runner.app"
do
  if [ -d "$candidate" ]; then
    CANDIDATE_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$candidate/Info.plist" 2>/dev/null || true)"
    if [ "$CANDIDATE_BUNDLE" = "$STAGING_BUNDLE" ]; then
      APP="$candidate"
      break
    fi
    echo "skipping $candidate because Bundle ID is ${CANDIDATE_BUNDLE:-missing}"
  fi
done
test -n "$APP" || { echo "staging Runner.app not found" >&2; exit 1; }

BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
DISPLAY="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$APP/Info.plist")"
test "$BUNDLE" = "$STAGING_BUNDLE"
test "$BUNDLE" != "$PRODUCTION_BUNDLE"
test "$DISPLAY" = "Puzzle Duel Staging"
test -s "$APP/GoogleService-Info.plist"
/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$APP/GoogleService-Info.plist" | grep -qx app.puzzleduel.puzzleDuelMobile.staging
FIREBASE_APP="$(/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$APP/GoogleService-Info.plist")"
test "$FIREBASE_APP" = "1:450107669068:ios:86859a85eb442fc77052e9"
test "$FIREBASE_APP" != "1:450107669068:ios:9ad1bc000cda2b217052e9"
/usr/libexec/PlistBuddy -c 'Print :GADApplicationIdentifier' "$APP/Info.plist" | grep -qx 'ca-app-pub-3940256099942544~1458002511'
/usr/libexec/PlistBuddy -c 'Print :PZDAppEnvironment' "$APP/Info.plist" | grep -qx staging
BUILT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist")"
BUILT_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist")"
test "$BUILT_VERSION" = "$MARKETING_VERSION" || {
  echo "Runner.app CFBundleShortVersionString $BUILT_VERSION does not match $MARKETING_VERSION" >&2
  exit 1
}
test "$BUILT_BUILD" = "$BUILD_NUMBER" || {
  echo "Runner.app CFBundleVersion $BUILT_BUILD does not match $BUILD_NUMBER" >&2
  exit 1
}
bash "$ROOT/ios/scripts/pzd_verify_staging_compiled_config.sh" "$APP"

echo "Built $APP"
echo "Install without uninstall:"
echo "  flutter install --release --flavor staging -d $DEVICE_ID"
echo "Or one command:"
echo "  bash scripts/ios_staging_release_build.sh --install"

if [ "$INSTALL_AFTER_BUILD" = 1 ]; then
  INSTALL_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
  test "$INSTALL_BUNDLE" = "$STAGING_BUNDLE" || {
    echo "refusing to install non-staging package $INSTALL_BUNDLE" >&2
    exit 1
  }
  flutter install --release --flavor staging -d "$DEVICE_ID"
fi
