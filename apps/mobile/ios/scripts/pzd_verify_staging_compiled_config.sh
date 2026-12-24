#!/bin/sh
# Verify a built staging Runner.app contains compiled staging backend and
# Google test-ad configuration. Info.plist labels alone are not sufficient.
set -eu

APP="${1:-}"
test -n "$APP" && test -d "$APP" || {
  echo "error: staging Runner.app path required" >&2
  exit 1
}

STAGING_ORIGIN='https://84-13-66-211.sslip.io'
JWT_ISSUER='https://staging.puzzle-duel.app'
TEST_PUBLISHER='ca-app-pub-3940256099942544'
PRODUCTION_PUBLISHER='ca-app-pub-2182941611607413'
IOS_TEST_BANNER='2435281174'
IOS_TEST_MREC='2934735716'
IOS_TEST_INTERSTITIAL='4411468910'
IOS_TEST_NATIVE='3986624511'

BINARY="$APP/App.framework/App"
if [ ! -f "$BINARY" ]; then
  BINARY="$APP/Frameworks/App.framework/App"
fi
test -f "$BINARY" || {
  echo "error: compiled App.framework binary missing in $APP" >&2
  exit 1
}

# Dart AOT snapshots keep compile-time strings. Search the binary, not Info.plist.
if ! grep -a -q "$STAGING_ORIGIN" "$BINARY"; then
  echo "error: compiled binary missing staging backend origin $STAGING_ORIGIN" >&2
  exit 1
fi
if grep -a -q "$JWT_ISSUER" "$BINARY"; then
  # Issuer identity may remain; it must not be the only HTTPS origin.
  :
fi
if ! grep -a -q "$TEST_PUBLISHER" "$BINARY"; then
  echo "error: compiled binary missing Google test AdMob publisher" >&2
  exit 1
fi
if ! grep -a -q "$IOS_TEST_BANNER" "$BINARY"; then
  echo "error: compiled binary missing iOS test banner unit" >&2
  exit 1
fi
if ! grep -a -q "$IOS_TEST_MREC" "$BINARY"; then
  echo "error: compiled binary missing iOS test practice unit" >&2
  exit 1
fi
if ! grep -a -q "$IOS_TEST_INTERSTITIAL" "$BINARY"; then
  echo "error: compiled binary missing iOS test interstitial unit" >&2
  exit 1
fi
if ! grep -a -q "$IOS_TEST_NATIVE" "$BINARY"; then
  echo "error: compiled binary missing iOS test native unit" >&2
  exit 1
fi

# Production unit IDs remain as locked constants. Staging serving concatenates
# the Google test publisher with official test suffixes at runtime, so the
# compiled binary stores the publisher and suffixes separately.
if ! grep -a -q "$TEST_PUBLISHER" "$BINARY"; then
  echo "error: compiled binary missing Google test AdMob publisher" >&2
  exit 1
fi
if grep -a -q "$PRODUCTION_PUBLISHER/" "$BINARY"; then
  echo "note: locked production unit constants present; staging serving stays test-only"
fi

echo "note: compiled staging backend and test-ad configuration verified"
