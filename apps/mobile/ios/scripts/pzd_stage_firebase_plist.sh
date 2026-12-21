#!/bin/sh
# Copies the staging GoogleService-Info.plist only for the staging Bundle ID.
# Production builds must not contain staging Firebase resources.
set -eu

DEST="${TARGET_BUILD_DIR:?}/${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}/GoogleService-Info.plist"
rm -f "$DEST"

BUNDLE="${PRODUCT_BUNDLE_IDENTIFIER:-}"
STAGING_BUNDLE='app.puzzleduel.puzzleDuelMobile.staging'
PRODUCTION_BUNDLE='app.puzzleduel.puzzleDuelMobile'
SOURCE="${PROJECT_DIR}/../firebase/staging/GoogleService-Info.plist"
EXPECTED_APP_ID='1:450107669068:ios:86859a85eb442fc77052e9'
LEGACY_APP_ID='1:450107669068:ios:9ad1bc000cda2b217052e9'

if [ "$BUNDLE" = "$STAGING_BUNDLE" ]; then
  test -f "$SOURCE" || { echo "error: Missing staging Firebase plist" >&2; exit 1; }
  GOT_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$SOURCE")"
  GOT_APP="$(/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$SOURCE")"
  GOT_PROJECT="$(/usr/libexec/PlistBuddy -c 'Print :PROJECT_ID' "$SOURCE")"
  test "$GOT_BUNDLE" = "$STAGING_BUNDLE" || { echo "error: staging plist BUNDLE_ID mismatch" >&2; exit 1; }
  test "$GOT_APP" = "$EXPECTED_APP_ID" || { echo "error: staging plist GOOGLE_APP_ID mismatch" >&2; exit 1; }
  test "$GOT_APP" != "$LEGACY_APP_ID" || { echo "error: staging plist must not use the legacy Firebase App ID" >&2; exit 1; }
  test "$GOT_PROJECT" = "puzzle-duel-staging" || { echo "error: staging plist PROJECT_ID mismatch" >&2; exit 1; }
  cp "$SOURCE" "$DEST"
  echo "note: copied staging Firebase plist for $STAGING_BUNDLE"
  exit 0
fi

if [ "$BUNDLE" = "$PRODUCTION_BUNDLE" ]; then
  if [ "${PZD_STAGING_FIREBASE:-0}" = "1" ]; then
    echo "error: production Bundle ID cannot enable staging Firebase" >&2
    exit 1
  fi
  echo "note: production build omitted staging Firebase plist"
  exit 0
fi

echo "error: unexpected PRODUCT_BUNDLE_IDENTIFIER '$BUNDLE'" >&2
exit 1
