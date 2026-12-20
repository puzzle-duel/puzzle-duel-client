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

case "$PZD_STAGING_BASE_URL" in
  https://*) ;;
  *) echo "HTTPS staging origin required: $PZD_STAGING_BASE_URL" >&2; exit 1 ;;
esac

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

echo "== signed iOS staging flavor release =="
# Do not uninstall the existing production-bundle or staging app.
flutter build ios --release --flavor staging \
  --dart-define=PZD_APP_ENV=staging \
  --dart-define=PZD_STAGING_BASE_URL="$PZD_STAGING_BASE_URL" \
  --dart-define=PZD_FIREBASE_CONFIGURED=true \
  --dart-define=PZD_DIAGNOSTIC_ENV=staging \
  --dart-define=PZD_STAGING_DIAGNOSTICS=true \
  --dart-define=PZD_PUBLIC_PROFILE_ENABLED=true \
  --dart-define=PZD_PLAYER_PROGRESSION_ENABLED=true \
  --dart-define=PZD_TOURNAMENT_CELESTIAL_FLOW_ENABLED=true \
  --dart-define=PZD_GOOGLE_SERVER_CLIENT_ID="$GOOGLE_SERVER_CLIENT_ID" \
  --dart-define=PZD_GOOGLE_IOS_CLIENT_ID="$GOOGLE_IOS_CLIENT_ID" \
  --dart-define=PZD_TEST_ADS=true

APP=""
for candidate in \
  "build/ios/iphoneos/Runner.app" \
  "build/ios/Release-staging-iphoneos/Runner.app"
do
  if [ -d "$candidate" ]; then
    APP="$candidate"
    break
  fi
done
test -n "$APP" || { echo "staging Runner.app not found" >&2; exit 1; }

BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
DISPLAY="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$APP/Info.plist")"
test "$BUNDLE" = "app.puzzleduel.puzzleDuelMobile.staging"
test "$DISPLAY" = "Puzzle Duel Staging"
test -s "$APP/GoogleService-Info.plist"
/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$APP/GoogleService-Info.plist" | grep -qx app.puzzleduel.puzzleDuelMobile.staging
FIREBASE_APP="$(/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$APP/GoogleService-Info.plist")"
test "$FIREBASE_APP" = "1:450107669068:ios:86859a85eb442fc77052e9"
test "$FIREBASE_APP" != "1:450107669068:ios:9ad1bc000cda2b217052e9"
/usr/libexec/PlistBuddy -c 'Print :GADApplicationIdentifier' "$APP/Info.plist" | grep -qx 'ca-app-pub-3940256099942544~1458002511'
/usr/libexec/PlistBuddy -c 'Print :PZDAppEnvironment' "$APP/Info.plist" | grep -qx staging

echo "Built $APP"
echo "Install without uninstall:"
echo "  flutter install --release -d $DEVICE_ID"
echo "Or one command:"
echo "  bash scripts/ios_staging_release_build.sh --install"

if [ "$INSTALL_AFTER_BUILD" = 1 ]; then
  flutter install --release -d "$DEVICE_ID"
fi
