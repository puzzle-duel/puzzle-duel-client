#!/usr/bin/env bash
# Build a signed Ad Hoc staging IPA and optionally upload to Firebase App Distribution.
# Upload/distribute NEVER runs unless PZD_OWNER_DISTRIBUTE=1 is set by the owner.
# Does not revoke certificates or provisioning profiles. Does not commit secrets.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

TEAM_ID='EB54J4K29W'
STAGING_BUNDLE='app.puzzleduel.puzzleDuelMobile.staging'
FIREBASE_APP_ID='1:450107669068:ios:86859a85eb442fc77052e9'
TESTER_GROUP="${PZD_FIREBASE_TESTER_GROUP:-}"
PROFILE_PATH="${PZD_ADHOC_PROVISIONING_PROFILE:-}"
EXPORT_DIR="${PZD_ADHOC_EXPORT_DIR:-$ROOT/build/ios/adhoc}"
DEVICE_UDID="${PZD_IOS_DEVICE_UDID:-}"

if [ "${1:-}" = "--distribute" ] && [ "${PZD_OWNER_DISTRIBUTE:-0}" != "1" ]; then
  echo "Refusing upload/distribute without explicit owner action PZD_OWNER_DISTRIBUTE=1" >&2
  exit 2
fi

echo "== signing identities (no revoke) =="
security find-identity -v -p codesigning | sed -n '1,20p'
if ! security find-identity -v -p codesigning | grep -q 'Apple Distribution'; then
  echo "BLOCKED: Apple Distribution certificate is missing. Do not revoke existing certificates." >&2
  echo "Owner: create an Apple Distribution certificate for team $TEAM_ID, then regenerate the Ad Hoc profile." >&2
  exit 3
fi

if [ -z "$PROFILE_PATH" ] || [ ! -f "$PROFILE_PATH" ]; then
  echo "BLOCKED: set PZD_ADHOC_PROVISIONING_PROFILE to the staging Ad Hoc .mobileprovision path." >&2
  echo "Owner: create an Ad Hoc profile for $STAGING_BUNDLE with Sign in with Apple and tester UDIDs." >&2
  exit 3
fi

PROFILE_PLIST="$(mktemp)"
security cms -D -i "$PROFILE_PATH" > "$PROFILE_PLIST"
PROFILE_APP="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$PROFILE_PLIST")"
PROFILE_TEAM="$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$PROFILE_PLIST")"
PROFILE_NAME="$(/usr/libexec/PlistBuddy -c 'Print :Name' "$PROFILE_PLIST")"
PROFILE_SIWA="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.developer.applesignin:0' "$PROFILE_PLIST" 2>/dev/null || true)"
test "$PROFILE_TEAM" = "$TEAM_ID" || { echo "profile Team ID mismatch: $PROFILE_TEAM" >&2; exit 1; }
test "$PROFILE_APP" = "$TEAM_ID.$STAGING_BUNDLE" || { echo "profile Bundle ID mismatch: $PROFILE_APP" >&2; exit 1; }
test "$PROFILE_SIWA" = "Default" || { echo "profile missing Sign in with Apple entitlement" >&2; exit 1; }
if [ -n "$DEVICE_UDID" ]; then
  if ! grep -q "$DEVICE_UDID" "$PROFILE_PLIST"; then
    echo "profile does not include tester UDID $DEVICE_UDID" >&2
    exit 1
  fi
fi
rm -f "$PROFILE_PLIST"

echo "== Firebase App ID check =="
test "$FIREBASE_APP_ID" = "1:450107669068:ios:86859a85eb442fc77052e9"
/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$ROOT/firebase/staging/GoogleService-Info.plist" | grep -qx "$FIREBASE_APP_ID"
/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$ROOT/firebase/staging/GoogleService-Info.plist" | grep -qx "$STAGING_BUNDLE"

bash "$ROOT/scripts/ios_staging_release_build.sh"

ARCHIVE="$EXPORT_DIR/PuzzleDuelStaging.xcarchive"
IPA_DIR="$EXPORT_DIR/ipa"
mkdir -p "$EXPORT_DIR"
rm -rf "$ARCHIVE" "$IPA_DIR"

echo "== archive staging flavor =="
xcodebuild -workspace ios/Runner.xcworkspace -scheme staging -configuration Release-staging \
  -archivePath "$ARCHIVE" -destination 'generic/platform=iOS' \
  DEVELOPMENT_TEAM="$TEAM_ID" archive

EXPORT_PLIST="$EXPORT_DIR/ExportOptions.plist"
cat > "$EXPORT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>ad-hoc</string>
  <key>teamID</key>
  <string>$TEAM_ID</string>
  <key>signingStyle</key>
  <string>manual</string>
  <key>provisioningProfiles</key>
  <dict>
    <key>$STAGING_BUNDLE</key>
    <string>$PROFILE_NAME</string>
  </dict>
</dict>
</plist>
EOF

echo "== export Ad Hoc IPA =="
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$IPA_DIR" -exportOptionsPlist "$EXPORT_PLIST"

IPA="$(find "$IPA_DIR" -name '*.ipa' | head -n 1)"
test -n "$IPA" || { echo "IPA export failed" >&2; exit 1; }

SHA="$(git -C "$ROOT/../.." rev-parse HEAD)"
VERSION="$(awk '/^version:/ {print $2}' pubspec.yaml)"
NOTES="Puzzle Duel Staging ${VERSION} sha=${SHA}"

echo "IPA ready: $IPA"
echo "Release notes: $NOTES"

if [ "${1:-}" != "--distribute" ]; then
  echo "Upload skipped. Re-run with --distribute and PZD_OWNER_DISTRIBUTE=1 after owner approval."
  exit 0
fi

test -n "$TESTER_GROUP" || { echo "PZD_FIREBASE_TESTER_GROUP is required for distribute" >&2; exit 1; }
command -v firebase >/dev/null || { echo "firebase CLI missing" >&2; exit 1; }

firebase appdistribution:distribute "$IPA" \
  --app "$FIREBASE_APP_ID" \
  --groups "$TESTER_GROUP" \
  --release-notes "$NOTES"
