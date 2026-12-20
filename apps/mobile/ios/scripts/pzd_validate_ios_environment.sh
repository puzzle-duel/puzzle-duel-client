#!/bin/sh
# Fail closed when staging/production identity, Firebase, or display name mix.
set -eu

BUNDLE="${PRODUCT_BUNDLE_IDENTIFIER:-}"
DISPLAY="${PZD_DISPLAY_NAME:-}"
ENV_NAME="${PZD_APP_ENVIRONMENT:-}"
ICON="${ASSETCATALOG_COMPILER_APPICON_NAME:-}"
PLIST="${TARGET_BUILD_DIR:?}/${INFOPLIST_PATH:?}"
FIREBASE_DEST="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/GoogleService-Info.plist"
ADMOB_APP_ID="$(/usr/libexec/PlistBuddy -c 'Print :GADApplicationIdentifier' "$PLIST" 2>/dev/null || true)"

STAGING_BUNDLE='app.puzzleduel.puzzleDuelMobile.staging'
PRODUCTION_BUNDLE='app.puzzleduel.puzzleDuelMobile'
STAGING_ADMOB_APP_ID='ca-app-pub-3940256099942544~1458002511'
PRODUCTION_ADMOB_APP_ID='ca-app-pub-2182941611607413~3570781475'
LEGACY_FIREBASE_APP_ID='1:450107669068:ios:9ad1bc000cda2b217052e9'
STAGING_FIREBASE_APP_ID='1:450107669068:ios:86859a85eb442fc77052e9'

case "$BUNDLE" in
  "$STAGING_BUNDLE")
    test "$ENV_NAME" = "staging" || { echo "error: staging bundle requires PZD_APP_ENVIRONMENT=staging" >&2; exit 1; }
    test "$DISPLAY" = "Puzzle Duel Staging" || { echo "error: staging display name mismatch" >&2; exit 1; }
    test "$ICON" = "AppIcon-Staging" || { echo "error: staging icon must be AppIcon-Staging" >&2; exit 1; }
    test -s "$FIREBASE_DEST" || { echo "error: staging build missing GoogleService-Info.plist" >&2; exit 1; }
    GOT_BUNDLE="$(/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$FIREBASE_DEST")"
    GOT_FIREBASE_APP="$(/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$FIREBASE_DEST")"
    test "$GOT_BUNDLE" = "$STAGING_BUNDLE" || { echo "error: built Firebase plist bundle mismatch" >&2; exit 1; }
    test "$GOT_FIREBASE_APP" = "$STAGING_FIREBASE_APP_ID" || { echo "error: staging Firebase App ID mismatch" >&2; exit 1; }
    test "$GOT_FIREBASE_APP" != "$LEGACY_FIREBASE_APP_ID" || { echo "error: staging build must not use the legacy Firebase App ID" >&2; exit 1; }
    test "$ADMOB_APP_ID" = "$STAGING_ADMOB_APP_ID" || { echo "error: staging AdMob App ID must be the Google sample ID" >&2; exit 1; }
    ;;
  "$PRODUCTION_BUNDLE")
    test "$ENV_NAME" = "production" || { echo "error: production bundle requires PZD_APP_ENVIRONMENT=production" >&2; exit 1; }
    test "$DISPLAY" = "Puzzle Duel" || { echo "error: production display name mismatch" >&2; exit 1; }
    test "$ICON" = "AppIcon" || { echo "error: production icon must remain AppIcon" >&2; exit 1; }
    test ! -e "$FIREBASE_DEST" || { echo "error: production build must not embed staging Firebase plist" >&2; exit 1; }
    test "$ADMOB_APP_ID" = "$PRODUCTION_ADMOB_APP_ID" || { echo "error: production AdMob App ID mismatch" >&2; exit 1; }
    test "$ADMOB_APP_ID" != "$STAGING_ADMOB_APP_ID" || { echo "error: production build must not use the staging sample AdMob App ID" >&2; exit 1; }
    if /usr/libexec/PlistBuddy -c 'Print :CFBundleURLTypes' "$PLIST" >/dev/null 2>&1; then
      if /usr/libexec/PlistBuddy -c 'Print :CFBundleURLTypes' "$PLIST" | grep -q '450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse'; then
        echo "error: production Info.plist contains staging Google URL scheme" >&2
        exit 1
      fi
    fi
    ;;
  *)
    echo "error: unexpected PRODUCT_BUNDLE_IDENTIFIER '$BUNDLE'" >&2
    exit 1
    ;;
esac

echo "note: iOS environment isolation checks passed for $BUNDLE"
