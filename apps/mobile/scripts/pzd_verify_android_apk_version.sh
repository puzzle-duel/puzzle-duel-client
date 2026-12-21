#!/usr/bin/env bash
# Verify a packaged Android APK uses the expected marketing version and versionCode.
set -euo pipefail

APK="${1:-}"
EXPECTED_VERSION="${2:-}"
EXPECTED_BUILD="${3:-}"

test -n "$APK" && test -s "$APK" || { echo "APK path missing" >&2; exit 1; }
test -n "$EXPECTED_VERSION" || { echo "expected marketing version missing" >&2; exit 1; }

AAPT2=""
if [ -n "${ANDROID_HOME:-}" ]; then
  AAPT2="$(find "$ANDROID_HOME/build-tools" -type f -name aapt2 -print | sort -V | tail -n 1)"
fi
if [ -z "$AAPT2" ] && [ -n "${ANDROID_SDK_ROOT:-}" ]; then
  AAPT2="$(find "$ANDROID_SDK_ROOT/build-tools" -type f -name aapt2 -print | sort -V | tail -n 1)"
fi
test -n "$AAPT2" && test -x "$AAPT2" || { echo "aapt2 missing" >&2; exit 1; }

BADGING="$("$AAPT2" dump badging "$APK")"
VERSION_NAME="$(printf '%s\n' "$BADGING" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p" | head -n 1)"
VERSION_CODE="$(printf '%s\n' "$BADGING" | sed -n "s/.*versionCode='\([^']*\)'.*/\1/p" | head -n 1)"

test "$VERSION_NAME" = "$EXPECTED_VERSION" || {
  echo "APK versionName $VERSION_NAME does not match $EXPECTED_VERSION" >&2
  exit 1
}
if [ -n "$EXPECTED_BUILD" ]; then
  test "$VERSION_CODE" = "$EXPECTED_BUILD" || {
    echo "APK versionCode $VERSION_CODE does not match $EXPECTED_BUILD" >&2
    exit 1
  }
fi
test -n "$VERSION_CODE" || { echo "APK versionCode missing" >&2; exit 1; }
echo "APK version verified: versionName=$VERSION_NAME versionCode=$VERSION_CODE"
