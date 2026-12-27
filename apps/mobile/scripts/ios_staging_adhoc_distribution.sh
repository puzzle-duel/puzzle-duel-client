#!/usr/bin/env bash
# Build a signed Ad Hoc staging IPA and optionally upload to Firebase App Distribution.
# Upload/distribute NEVER runs unless PZD_OWNER_DISTRIBUTE=1 is set by the owner.
# Does not revoke certificates or provisioning profiles. Does not commit secrets.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

TEAM_ID='EB54J4K29W'
STAGING_BUNDLE='app.puzzleduel.puzzleDuelMobile.staging'
PRODUCTION_BUNDLE='app.puzzleduel.puzzleDuelMobile'
FIREBASE_APP_ID='1:450107669068:ios:86859a85eb442fc77052e9'
LEGACY_FIREBASE_APP_ID='1:450107669068:ios:9ad1bc000cda2b217052e9'
STAGING_ADMOB_APP_ID='ca-app-pub-3940256099942544~1458002511'
PRODUCTION_ADMOB_APP_ID='ca-app-pub-2182941611607413~3570781475'
GOOGLE_IOS_CLIENT='450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse'
TESTER_GROUP="${PZD_FIREBASE_TESTER_GROUP:-}"
PROFILE_PATH="${PZD_ADHOC_PROVISIONING_PROFILE:-}"
EXPORT_DIR="${PZD_ADHOC_EXPORT_DIR:-$ROOT/build/ios/adhoc}"
DEVICE_UDID="${PZD_IOS_DEVICE_UDID:-}"

if [ "${1:-}" = "--distribute" ] && [ "${PZD_OWNER_DISTRIBUTE:-0}" != "1" ]; then
  echo "Refusing upload/distribute without explicit owner action PZD_OWNER_DISTRIBUTE=1" >&2
  exit 2
fi
if [ "${1:-}" = "--distribute" ] && [ -n "${GITHUB_RUN_ATTEMPT:-}" ] && [ "${GITHUB_RUN_ATTEMPT}" != "1" ]; then
  echo "Refusing distribution rerun; previous owner approval cannot authorize a new package" >&2
  exit 2
fi

if [ "${1:-}" = "--distribute" ] && [ "${PZD_IOS_CI_SIGNING:-0}" != "1" ]; then
  echo "distribution requires the dedicated owner-approved iOS workflow" >&2
  exit 2
fi
bash "$ROOT/scripts/pzd_ios_staging_distribution_gate.sh"

CI_KEYCHAIN=""
PROFILE_UUID=""
CI_XCCONFIG="$ROOT/ios/Flutter/Release-staging.xcconfig"
CI_XCCONFIG_BACKUP=""
decode_base64_secret() {
  python3 -c 'import base64,sys; data=sys.stdin.read(); sys.stdout.buffer.write(base64.b64decode("".join(data.split())))'
}
cleanup_ci_signing() {
  if [ -n "$CI_KEYCHAIN" ] && [ -f "$CI_KEYCHAIN" ]; then
    security delete-keychain "$CI_KEYCHAIN" >/dev/null 2>&1 || true
  fi
  if [ -n "$PROFILE_UUID" ]; then
    rm -f "$HOME/Library/MobileDevice/Provisioning Profiles/${PROFILE_UUID}.mobileprovision" \
      "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles/${PROFILE_UUID}.mobileprovision"
  fi
  if [ -n "$CI_XCCONFIG_BACKUP" ] && [ -f "$CI_XCCONFIG_BACKUP" ]; then
    mv "$CI_XCCONFIG_BACKUP" "$CI_XCCONFIG"
  fi
  rm -f "${RUNNER_TEMP:-/tmp}/pzd-ios-distribution.p12" \
    "${RUNNER_TEMP:-/tmp}/pzd-ios-staging-adhoc.mobileprovision" \
    "${RUNNER_TEMP:-/tmp}/firebase-service-account.json"
}
trap cleanup_ci_signing EXIT

if [ "${PZD_IOS_CI_SIGNING:-0}" = "1" ]; then
  echo "== CI ephemeral signing setup =="
  if [ -z "${PZD_IOS_DISTRIBUTION_P12_BASE64:-}" ] || [ -z "${PZD_IOS_DISTRIBUTION_P12_PASSWORD:-}" ] || [ -z "${PZD_IOS_STAGING_ADHOC_PROFILE_BASE64:-}" ]; then
    echo "BLOCKED: missing iOS signing secrets PZD_IOS_DISTRIBUTION_P12_BASE64 / PZD_IOS_DISTRIBUTION_P12_PASSWORD / PZD_IOS_STAGING_ADHOC_PROFILE_BASE64" >&2
    exit 3
  fi
  umask 077
  CI_KEYCHAIN="${RUNNER_TEMP:-/tmp}/pzd-ios-signing.keychain-db"
  KEYCHAIN_PASSWORD="$(openssl rand -base64 32)"
  printf '%s' "$PZD_IOS_DISTRIBUTION_P12_BASE64" | decode_base64_secret > "${RUNNER_TEMP:-/tmp}/pzd-ios-distribution.p12"
  printf '%s' "$PZD_IOS_STAGING_ADHOC_PROFILE_BASE64" | decode_base64_secret > "${RUNNER_TEMP:-/tmp}/pzd-ios-staging-adhoc.mobileprovision"
  test -s "${RUNNER_TEMP:-/tmp}/pzd-ios-distribution.p12"
  test -s "${RUNNER_TEMP:-/tmp}/pzd-ios-staging-adhoc.mobileprovision"
  PROFILE_PATH="${RUNNER_TEMP:-/tmp}/pzd-ios-staging-adhoc.mobileprovision"
  security create-keychain -p "$KEYCHAIN_PASSWORD" "$CI_KEYCHAIN"
  security set-keychain-settings -lut 21600 "$CI_KEYCHAIN"
  security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$CI_KEYCHAIN"
  security list-keychains -d user -s "$CI_KEYCHAIN" $(security list-keychains -d user | tr -d '"')
  security import "${RUNNER_TEMP:-/tmp}/pzd-ios-distribution.p12" -k "$CI_KEYCHAIN" -P "$PZD_IOS_DISTRIBUTION_P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security -T /usr/bin/xcodebuild -T /usr/bin/productsign
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$CI_KEYCHAIN" >/dev/null
  PROFILE_UUID="$(python3 - "$PROFILE_PATH" <<'PY'
import plistlib, subprocess, sys
profile = plistlib.loads(subprocess.check_output(["security", "cms", "-D", "-i", sys.argv[1]]))
print(profile["UUID"])
PY
)"
  mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles" "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
  cp "$PROFILE_PATH" "$HOME/Library/MobileDevice/Provisioning Profiles/${PROFILE_UUID}.mobileprovision"
  cp "$PROFILE_PATH" "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles/${PROFILE_UUID}.mobileprovision"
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
test "$FIREBASE_APP_ID" != "$LEGACY_FIREBASE_APP_ID"
/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$ROOT/firebase/staging/GoogleService-Info.plist" | grep -qx "$FIREBASE_APP_ID"
/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$ROOT/firebase/staging/GoogleService-Info.plist" | grep -qx "$STAGING_BUNDLE"

echo "== allocate monotonic staging version =="
MARKETING_VERSION="$(python3 "$ROOT/scripts/pzd_pubspec_marketing_version.py")"
if [ "${1:-}" = "--distribute" ] || [ -n "${GOOGLE_APPLICATION_CREDENTIALS:-}" ]; then
  if [ -z "${GOOGLE_APPLICATION_CREDENTIALS:-}" ] || [ ! -s "${GOOGLE_APPLICATION_CREDENTIALS}" ]; then
    echo "BLOCKED: Firebase credentials are required to allocate a monotonic staging build number" >&2
    exit 3
  fi
  BUILD_NUMBER="$(python3 "$ROOT/scripts/pzd_next_staging_build_number.py" --app "$FIREBASE_APP_ID")"
else
  BUILD_NUMBER="${PZD_STAGING_BUILD_NUMBER:-$(python3 "$ROOT/scripts/pzd_pubspec_marketing_version.py" --fallback-build)}"
  echo "Firebase credentials absent; using local fallback build $BUILD_NUMBER for export-only"
fi
export PZD_STAGING_MARKETING_VERSION="$MARKETING_VERSION"
export PZD_STAGING_BUILD_NUMBER="$BUILD_NUMBER"
echo "allocated staging version=$MARKETING_VERSION build=$BUILD_NUMBER"

if [ -n "${PZD_RELEASE_NOTES:-}" ]; then
  echo "Refusing manual release notes override; notes must come from the verified commit manifest" >&2
  exit 1
fi
NOTES_MODE="preview"
if [ "${1:-}" = "--distribute" ]; then
  NOTES_MODE="distribute"
fi
NOTES="$(python3 "$ROOT/scripts/pzd_staging_release_notes.py" --version "$MARKETING_VERSION" --build "$BUILD_NUMBER" --platform ios --mode "$NOTES_MODE")"

if [ "$NOTES_MODE" = "distribute" ]; then
  # Verified current release evidence. PZD-78 is the cumulative league entry.
  printf '%s\n' "$NOTES" | grep -Eq '^PZD-(71|78) — ' || {
    echo "BLOCKED: verified staging league release note missing" >&2; exit 1;
  }
  printf '%s\n' "$NOTES" | grep -q '^PZD-79 — ' || {
    echo "BLOCKED: PZD-79 verified staging release note missing" >&2; exit 1;
  }
fi

bash "$ROOT/scripts/ios_staging_release_build.sh"

ARCHIVE="$EXPORT_DIR/PuzzleDuelStaging.xcarchive"
IPA_DIR="$EXPORT_DIR/ipa"
mkdir -p "$EXPORT_DIR"
rm -rf "$ARCHIVE" "$IPA_DIR"

echo "== archive staging flavor =="
ARCHIVE_ARGS=(
  -workspace ios/Runner.xcworkspace
  -scheme staging
  -configuration Release-staging
  -archivePath "$ARCHIVE"
  -destination 'generic/platform=iOS'
  DEVELOPMENT_TEAM="$TEAM_ID"
)
ARCHIVE_ARGS+=(
  FLUTTER_BUILD_NAME="$MARKETING_VERSION"
  FLUTTER_BUILD_NUMBER="$BUILD_NUMBER"
  MARKETING_VERSION="$MARKETING_VERSION"
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER"
)
# Pin the same validated Flutter defines for the second (Xcode archive)
# compile rather than relying on an incidental cached build configuration.
STAGING_DART_DEFINES="$(python3 - "$ROOT/ios/Flutter/Generated.xcconfig" <<'PY'
import base64, pathlib, sys
lines = pathlib.Path(sys.argv[1]).read_text().splitlines()
values = [line.split("=", 1)[1] for line in lines if line.startswith("DART_DEFINES=")]
if len(values) != 1:
    raise SystemExit("Missing or ambiguous generated DART_DEFINES")
defines = [base64.b64decode(value, validate=True).decode() for value in values[0].split(",")]
for required in ("PZD_APP_ENV=staging", "PZD_STAGING_BASE_URL=https://84-13-66-211.sslip.io",
                 "PZD_FIREBASE_CONFIGURED=true", "PZD_DIAGNOSTIC_ENV=staging",
                 "PZD_STAGING_DIAGNOSTICS=true", "PZD_PUBLIC_PROFILE_ENABLED=true",
                 "PZD_PLAYER_PROGRESSION_ENABLED=true", "PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=true",
                 "PZD_PRACTICE_DYNAMIC_FUN_ENABLED=true", "PZD_PRACTICE_CELESTIAL_FEEDBACK=true",
                 "PZD_PRACTICE_CELESTIAL_FLOW_ENABLED=true",
                 "PZD_TOURNAMENT_CELESTIAL_FLOW_ENABLED=true", "PZD_TEST_ADS=true"):
    key = required.split("=", 1)[0]
    if [value for value in defines if value.split("=", 1)[0] == key] != [required]:
        raise SystemExit("Missing or conflicting archive define: " + key)
print(values[0])
PY
)"
ARCHIVE_ARGS+=("DART_DEFINES=$STAGING_DART_DEFINES")
echo "staging archive defines verified"
if [ "${PZD_IOS_CI_SIGNING:-0}" = "1" ]; then
  # Apply Manual Distribution signing only to Runner. A global
  # provisioning profile breaks SPM/CocoaPods targets, and a
  # conditional CODE_SIGN_IDENTITY override is misparsed by xcodebuild.
  CI_XCCONFIG_BACKUP="$(mktemp)"
  cp "$CI_XCCONFIG" "$CI_XCCONFIG_BACKUP"
  cat >> "$CI_XCCONFIG" <<EOF
CODE_SIGN_STYLE = Manual
CODE_SIGN_IDENTITY = Apple Distribution
PROVISIONING_PROFILE_SPECIFIER = $PROFILE_NAME
DEVELOPMENT_TEAM = $TEAM_ID
FLUTTER_BUILD_NAME = $MARKETING_VERSION
FLUTTER_BUILD_NUMBER = $BUILD_NUMBER
MARKETING_VERSION = $MARKETING_VERSION
CURRENT_PROJECT_VERSION = $BUILD_NUMBER
EOF
  ARCHIVE_ARGS+=(
    CODE_SIGN_STYLE=Manual
    CODE_SIGN_IDENTITY="Apple Distribution"
    OTHER_CODE_SIGN_FLAGS="--keychain ${CI_KEYCHAIN}"
  )
fi
xcodebuild "${ARCHIVE_ARGS[@]}" archive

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
  <key>signingCertificate</key>
  <string>Apple Distribution</string>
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

verify_staging_ipa() {
  local ipa="$1"
  local work
  work="$(mktemp -d)"
  unzip -q "$ipa" -d "$work"
  local app
  app="$(find "$work/Payload" -name '*.app' -maxdepth 1 | head -n 1)"
  test -n "$app" || { echo "IPA payload missing" >&2; rm -rf "$work"; exit 1; }

  local bundle display env_name version build admob firebase_app firebase_bundle
  bundle="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")"
  display="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$app/Info.plist")"
  env_name="$(/usr/libexec/PlistBuddy -c 'Print :PZDAppEnvironment' "$app/Info.plist")"
  version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Info.plist")"
  build="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Info.plist")"
  admob="$(/usr/libexec/PlistBuddy -c 'Print :GADApplicationIdentifier' "$app/Info.plist")"

  test "$bundle" = "$STAGING_BUNDLE" || { echo "IPA Bundle ID is not staging: $bundle" >&2; rm -rf "$work"; exit 1; }
  test "$bundle" != "$PRODUCTION_BUNDLE" || { echo "Production IPA cannot be uploaded to staging App Distribution" >&2; rm -rf "$work"; exit 1; }
  test "$display" = "Puzzle Duel Staging" || { echo "IPA display name mismatch: $display" >&2; rm -rf "$work"; exit 1; }
  test "$env_name" = "staging" || { echo "IPA backend environment is not staging: $env_name" >&2; rm -rf "$work"; exit 1; }
  test -n "$version" && test -n "$build" || { echo "IPA version/build missing" >&2; rm -rf "$work"; exit 1; }
  test "$version" = "$MARKETING_VERSION" || { echo "IPA CFBundleShortVersionString $version does not match $MARKETING_VERSION" >&2; rm -rf "$work"; exit 1; }
  test "$build" = "$BUILD_NUMBER" || { echo "IPA CFBundleVersion $build does not match $BUILD_NUMBER" >&2; rm -rf "$work"; exit 1; }
  test "$admob" = "$STAGING_ADMOB_APP_ID" || { echo "IPA AdMob App ID is not the staging sample ID: $admob" >&2; rm -rf "$work"; exit 1; }
  test "$admob" != "$PRODUCTION_ADMOB_APP_ID" || { echo "IPA contains production AdMob App ID" >&2; rm -rf "$work"; exit 1; }

  test -s "$app/GoogleService-Info.plist" || { echo "IPA missing staging Firebase plist" >&2; rm -rf "$work"; exit 1; }
  firebase_app="$(/usr/libexec/PlistBuddy -c 'Print :GOOGLE_APP_ID' "$app/GoogleService-Info.plist")"
  firebase_bundle="$(/usr/libexec/PlistBuddy -c 'Print :BUNDLE_ID' "$app/GoogleService-Info.plist")"
  test "$firebase_app" = "$FIREBASE_APP_ID" || { echo "IPA Firebase App ID mismatch: $firebase_app" >&2; rm -rf "$work"; exit 1; }
  test "$firebase_app" != "$LEGACY_FIREBASE_APP_ID" || { echo "IPA uses legacy Firebase App ID" >&2; rm -rf "$work"; exit 1; }
  test "$firebase_bundle" = "$STAGING_BUNDLE" || { echo "IPA Firebase Bundle ID mismatch" >&2; rm -rf "$work"; exit 1; }

  /usr/libexec/PlistBuddy -c 'Print :CFBundleURLTypes' "$app/Info.plist" | grep -q "$GOOGLE_IOS_CLIENT" \
    || { echo "IPA missing staging Google OAuth URL scheme" >&2; rm -rf "$work"; exit 1; }

  bash "$ROOT/ios/scripts/pzd_verify_staging_compiled_config.sh" "$app" \
    || { echo "IPA compiled backend/ad configuration is not staging" >&2; rm -rf "$work"; exit 1; }

  codesign --verify --deep --strict "$app" \
    || { echo "IPA code signature verification failed" >&2; rm -rf "$work"; exit 1; }
  local signature_info
  signature_info="$(codesign -dv --verbose=4 "$app" 2>&1 || true)"
  echo "$signature_info" | grep -q "TeamIdentifier=$TEAM_ID" \
    || { echo "IPA Team ID is not $TEAM_ID" >&2; rm -rf "$work"; exit 1; }
  echo "$signature_info" | grep -q 'Authority=Apple Distribution' \
    || { echo "IPA is not signed with Apple Distribution" >&2; rm -rf "$work"; exit 1; }

  local entitlements
  entitlements="$(codesign -d --entitlements :- "$app" 2>/dev/null || true)"
  echo "$entitlements" | grep -q 'com.apple.developer.applesignin' \
    || { echo "IPA missing Sign in with Apple entitlement" >&2; rm -rf "$work"; exit 1; }
  echo "$entitlements" | grep -q 'application-identifier' \
    || { echo "IPA missing application-identifier entitlement" >&2; rm -rf "$work"; exit 1; }
  echo "$entitlements" | grep -q "$TEAM_ID.$STAGING_BUNDLE" \
    || { echo "IPA application-identifier is not the staging Bundle ID" >&2; rm -rf "$work"; exit 1; }
  echo "$entitlements" | grep -A1 'get-task-allow' | grep -q '<false/>' \
    || { echo "IPA get-task-allow is not false" >&2; rm -rf "$work"; exit 1; }

  test -s "$app/embedded.mobileprovision" || { echo "IPA missing embedded Ad Hoc profile" >&2; rm -rf "$work"; exit 1; }
  local embedded
  embedded="$(mktemp)"
  security cms -D -i "$app/embedded.mobileprovision" > "$embedded"
  local embedded_app embedded_team embedded_siwa embedded_get_task
  embedded_app="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:application-identifier' "$embedded")"
  embedded_team="$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$embedded")"
  embedded_siwa="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:com.apple.developer.applesignin:0' "$embedded" 2>/dev/null || true)"
  embedded_get_task="$(/usr/libexec/PlistBuddy -c 'Print :Entitlements:get-task-allow' "$embedded" 2>/dev/null || true)"
  test "$embedded_team" = "$TEAM_ID" || { echo "embedded profile Team ID mismatch" >&2; rm -rf "$work"; exit 1; }
  test "$embedded_app" = "$TEAM_ID.$STAGING_BUNDLE" || { echo "embedded profile Bundle ID mismatch" >&2; rm -rf "$work"; exit 1; }
  test "$embedded_siwa" = "Default" || { echo "embedded profile missing Sign in with Apple" >&2; rm -rf "$work"; exit 1; }
  test "$embedded_get_task" = "false" || { echo "embedded profile get-task-allow is not false" >&2; rm -rf "$work"; exit 1; }
  python3 - "$embedded" <<'PY' || { echo "embedded profile is expired" >&2; rm -f "$embedded"; rm -rf "$work"; exit 1; }
import datetime, plistlib, sys
with open(sys.argv[1], "rb") as handle:
    profile = plistlib.load(handle)
expiration = profile.get("ExpirationDate")
if expiration is None:
    raise SystemExit("missing ExpirationDate")
now = datetime.datetime.now(datetime.timezone.utc)
if expiration.tzinfo is None:
    expiration = expiration.replace(tzinfo=datetime.timezone.utc)
if expiration <= now:
    raise SystemExit("expired")
devices = profile.get("ProvisionedDevices") or []
if not devices:
    raise SystemExit("no ProvisionedDevices")
PY
  if /usr/libexec/PlistBuddy -c 'Print :ProvisionsAllDevices' "$embedded" >/dev/null 2>&1; then
    echo "embedded profile provisions all devices; expected Ad Hoc" >&2
    rm -f "$embedded"
    rm -rf "$work"
    exit 1
  fi
  /usr/libexec/PlistBuddy -c 'Print :ProvisionedDevices' "$embedded" >/dev/null \
    || { echo "embedded profile is not Ad Hoc (no ProvisionedDevices)" >&2; rm -rf "$work"; exit 1; }
  if [ -n "$DEVICE_UDID" ]; then
    grep -q "$DEVICE_UDID" "$embedded" \
      || { echo "embedded profile does not include tester UDID $DEVICE_UDID" >&2; rm -f "$embedded"; rm -rf "$work"; exit 1; }
  fi
  rm -f "$embedded"

  echo "IPA verified: bundle=$bundle firebase=$firebase_app admob=$admob version=$version build=$build"
  rm -rf "$work"
}

echo "== verify exported staging IPA =="
verify_staging_ipa "$IPA"

echo "IPA ready: $IPA"
echo "Release notes: $NOTES"

if [ "${1:-}" != "--distribute" ]; then
  echo "Upload skipped. Re-run with --distribute and PZD_OWNER_DISTRIBUTE=1 after owner approval."
  exit 0
fi

test -n "$TESTER_GROUP" || { echo "PZD_FIREBASE_TESTER_GROUP is required for distribute" >&2; exit 1; }
if [ "${PZD_IOS_CI_SIGNING:-0}" = "1" ] && [ "$TESTER_GROUP" != "internal-testers" ]; then
  echo "CI distribution is limited to internal-testers" >&2
  exit 1
fi
command -v firebase >/dev/null || { echo "firebase CLI missing" >&2; exit 1; }
if [ "${PZD_IOS_CI_SIGNING:-0}" = "1" ]; then
  if [ -z "${GOOGLE_APPLICATION_CREDENTIALS:-}" ] || [ ! -s "${GOOGLE_APPLICATION_CREDENTIALS}" ]; then
    echo "BLOCKED: Firebase service account credentials are missing" >&2
    exit 3
  fi
fi

# Re-verify immediately before upload so a swapped IPA cannot be distributed.
verify_staging_ipa "$IPA"
case "$IPA" in
  *production*|*Production*) echo "Refusing production-named IPA upload" >&2; exit 1 ;;
esac

firebase appdistribution:distribute "$IPA" \
  --app "$FIREBASE_APP_ID" \
  --groups "$TESTER_GROUP" \
  --release-notes "$NOTES"
