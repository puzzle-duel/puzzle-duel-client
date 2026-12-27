# PZD-52 — Native Firebase staging build

Firebase project: `puzzle-duel-staging`. Native configuration is opt-in; production builds must not include staging Firebase resources. The committed `pubspec.lock` is resolved with Flutter 3.50.0 / Dart 3.14.0 and includes the Firebase Core and Crashlytics dependency graph.

## Android staging (release APK)

Use JDK 21 with the pinned Android Gradle Plugin 9.3.1 toolchain.

From `apps/mobile`:

```sh
flutter pub get --enforce-lockfile
ORG_GRADLE_PROJECT_pzdStagingFirebase=true flutter build apk --release \
  --dart-define=PZD_FIREBASE_CONFIGURED=true \
  --dart-define=PZD_DIAGNOSTIC_ENV=staging \
  --dart-define=PZD_STAGING_DIAGNOSTICS=true
```

The Android Google Services Gradle plugin is applied only when the Gradle property `pzdStagingFirebase=true`. The `android/app/google-services.json` file is inert otherwise.

Marketing version comes only from `apps/mobile/pubspec.yaml` (`0.0.9`). Signed staging distribution allocates a platform-specific monotonic build number / `versionCode` as `max(Firebase buildVersion) + 1`. Marketing version changes do not reset that counter. Release notes are generated from `docs/releases/<version>.json` at the build commit.

## iOS staging (unsigned CI build)

From `apps/mobile` on macOS:

```sh
flutter pub get --enforce-lockfile
flutter build ios --release --no-codesign --flavor staging \
  --dart-define=PZD_APP_ENV=staging \
  --dart-define=PZD_FIREBASE_CONFIGURED=true \
  --dart-define=PZD_DIAGNOSTIC_ENV=staging \
  --dart-define=PZD_STAGING_DIAGNOSTICS=true
```

The staging flavor Bundle ID is `app.puzzleduel.puzzleDuelMobile.staging`. The Runner Xcode build phase copies `firebase/staging/GoogleService-Info.plist` only for that Bundle ID and verifies `GOOGLE_APP_ID` `1:450107669068:ios:86859a85eb442fc77052e9`. The legacy App ID `1:450107669068:ios:9ad1bc000cda2b217052e9` must not be copied into a staging build. Production flavor `production` uses Bundle ID `app.puzzleduel.puzzleDuelMobile` and must not embed the staging plist. Production Firebase stays fail-closed until a separate production Firebase project exists. Staging AdMob uses Google sample App ID `ca-app-pub-3940256099942544~1458002511`. Android builds stay unflavored.

## Optional: Tournament client prediction (PZD-57)

Default **OFF**. To UAT the predict → animate → FIFO queue pipeline on staging only, add:

```text
--dart-define=PZD_TOURNAMENT_PREDICTION=true
```

Omit the define (or set `false`) to preserve RC wait-for-POST behavior. Practice is unaffected. See `docs/features/PZD-57-TOURNAMENT-CLIENT-PREDICTION.md`.

## Release gates

1. Flutter 3.50.0 `pub get --enforce-lockfile`, `analyze`, and `test` pass.
2. Android staging and production release APKs build; staging resources are present only in staging.
3. iOS staging and production builds succeed; staging plist is present only in staging.
4. Staging App Distribution, device UAT, Crashlytics ingestion, and symbolication are verified separately.

## iOS staging App Distribution (PZD-69)

Signed Ad Hoc IPA and Firebase upload run only from manual `workflow_dispatch` with `owner_approved_distribute=true` on `.github/workflows/ios-firebase-staging.yml`, or PZD-52 with both `distribute_ios_owner_uat=true` and `owner_approved_distribute=true`. Android upload runs only from manual `workflow_dispatch` with `owner_approved_distribute=true`. PR builds, feature-branch notes, `version/**` pushes, CI PASS, merge, Jira Done and workflow reruns do not distribute. Tester group is `internal-testers`. Before upload the IPA `CFBundleShortVersionString` must match the pubspec marketing version and `CFBundleVersion` must match the allocated monotonic build number. Owner approval for one package does not approve the next package. See `docs/staging/PZD-70-JIRA-RELEASE-NOTES.md`.

**NOT YET VERIFIED:** Physical-device ingestion, symbolication, and Firebase App Distribution. Do not mark PZD-52 Done before these gates.

## PZD-79 final resolver UAT build preflight

Both iOS and Android staging builds must include the same approved new gameplay flows without a new product flag; server-ranked final epoch must be verified after authorized staging activation. Build snippets above are native compilation verification, not complete device-distribution recipes. For signed UAT use the full trusted health preflight, staging transport, matching OAuth/Firebase/diagnostic/test-ad configuration and owner-approved packaging runbook in `docs/staging/SERVER-CONFIG.md`. Do not use old epoch merely to obtain a passing build. Verify zero fixed obstacles across Practice, Tournament, Wombo plus tutorial and Log Gönder/Inspector. Separate iOS distribute verification may be cancelled; native build PASS is not distribution or physical UAT PASS.
