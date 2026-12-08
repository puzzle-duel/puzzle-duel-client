#!/usr/bin/env bash
# Signed iOS staging release for Log Gönder / Crash Test / Inspector UAT.
# Does not claim UAT PASS. Physical device interaction remains mandatory.
set -euo pipefail

DEVICE_ID="${PZD_IOS_DEVICE_ID:-00008160-001C5C993E80000A}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export PZD_STAGING_BASE_URL="${PZD_STAGING_BASE_URL:-https://84-13-66-211.sslip.io}"
case "$PZD_STAGING_BASE_URL" in
  https://*) ;;
  *) echo "HTTPS staging origin required"; exit 1 ;;
esac

echo "== Trusted HTTPS /healthz preflight =="
code="$(curl -sS -o /tmp/pzd-healthz.json -w '%{http_code}' --connect-timeout 5 --max-time 15 \
  "${PZD_STAGING_BASE_URL%/}/healthz")"
test "$code" = 200 || {
  echo "healthz failed HTTP $code"
  cat /tmp/pzd-healthz.json || true
  exit 1
}
echo "healthz HTTP 200 at $PZD_STAGING_BASE_URL"

echo "== flutter pub get =="
flutter pub get --enforce-lockfile

echo "== signed iOS release build (local) =="
PZD_STAGING_FIREBASE=1 flutter build ios --release \
  --dart-define=PZD_STAGING_BASE_URL="$PZD_STAGING_BASE_URL" \
  --dart-define=PZD_FIREBASE_CONFIGURED=true \
  --dart-define=PZD_DIAGNOSTIC_ENV=staging \
  --dart-define=PZD_STAGING_DIAGNOSTICS=true \
  --dart-define=PZD_PUBLIC_PROFILE_ENABLED=true \
  --dart-define=PZD_PLAYER_PROGRESSION_ENABLED=true \
  --dart-define=PZD_GOOGLE_SERVER_CLIENT_ID=450107669068-a4l8vrgas78rqdm8aou7kvnhsldkafbi.apps.googleusercontent.com \
  --dart-define=PZD_GOOGLE_IOS_CLIENT_ID=450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse.apps.googleusercontent.com

echo "== install release over existing app =="
echo "Device: $DEVICE_ID (unlock + cable/LAN Developer Mode required)"
flutter install --release -d "$DEVICE_ID"

cat <<'EOF'

== Manual UAT checklist (NOT automatic) ==
1. Launch Puzzle Duel from the iPhone home screen (detach Mac terminal).
2. Guest: Settings → Log Gönder (UAT) visible → tap → expect HTTP 201 + reportId.
3. Run backend workflow "PZD Staging Unified Request Log Inspector" with that reportId.
4. Capture a recent x-request-id / requestId and correlate in the same Inspector.
5. Verified Apple/Google account: repeat Log Gönder + Inspector.
6. Crash Test (STAGING) visible; Firebase configured shows honest status; only crash with consent.
7. Own profile: Level 1 / 0 XP when no awards (after backend #97 deploy).
8. Eligible official series completion: exactly-once +100 XP banner/receipt; replay grants no second XP.
9. Record PASS/FAIL/NOT_RUN with exact SHA, reportId, requestId in DEVELOPMENT-HISTORY + Jira.
EOF
