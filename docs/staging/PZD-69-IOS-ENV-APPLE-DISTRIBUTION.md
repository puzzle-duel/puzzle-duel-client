# PZD-69 — iOS staging/production isolation, Sign in with Apple, App Distribution

Owner approval is required before merge, production release, or tester distribution.

## Identities

| | Staging | Production |
| --- | --- | --- |
| App name | Puzzle Duel Staging | Puzzle Duel |
| Bundle ID | `app.puzzleduel.puzzleDuelMobile.staging` | `app.puzzleduel.puzzleDuelMobile` |
| Backend | `https://84-13-66-211.sslip.io` | **undefined — do not invent** |
| Firebase | `puzzle-duel-staging` / `1:450107669068:ios:86859a85eb442fc77052e9` | **undefined — do not invent** |
| UAT diagnostics / studios | Enabled | Disabled |
| Icon | Production artwork + STG badge | Unchanged `AppIcon` |
| AdMob App ID | `ca-app-pub-3940256099942544~1458002511` (Google sample) | `ca-app-pub-2182941611607413~3570781475` |
| Ad units | Google official test banner/interstitial IDs | Owner production IDs preserved; serving locked |
| Firebase App ID | `1:450107669068:ios:86859a85eb442fc77052e9` | Fail-closed until a separate production Firebase project exists |

The legacy Firebase iOS record `1:450107669068:ios:9ad1bc000cda2b217052e9` stays in `puzzle-duel-staging` and must not be used by the staging flavor. Do not delete either Firebase record.

The previous staging install used the production Bundle ID. The new staging app is a separate install. Do **not** uninstall the existing app.

## Google OAuth (unchanged)

- iOS Client ID: `450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse.apps.googleusercontent.com`
- Server Client ID: `450107669068-a4l8vrgas78rqdm8aou7kvnhsldkafbi.apps.googleusercontent.com`
- Reversed scheme: `com.googleusercontent.apps.450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse`

The staging iOS OAuth client Bundle ID was updated by the owner to the staging Bundle ID. Do not change Web or Android OAuth clients.

## Physical iPhone staging build/install

Trusted TLS `/healthz` HTTP 200 is mandatory. Device: `00008160-001C5C993E80000A`.

```sh
cd apps/mobile
bash scripts/ios_staging_release_build.sh --install
```

The previous two-step method remains valid. Install must use the staging flavor so a leftover production `Runner.app` cannot be installed:

```sh
cd apps/mobile
bash scripts/ios_staging_release_build.sh
flutter install --release --flavor staging -d 00008160-001C5C993E80000A
```

The staging release script pins the last successful physical UAT gameplay flags: Practice Combo Friendly, Dynamic Fun, Celestial Feedback, Practice Celestial Flow and Tournament Celestial Flow.

Launch **Puzzle Duel Staging** from the home screen. The older production-bundle install remains a separate icon.

## Backend Apple audience (staging)

```text
PZD_STAGING_APPLE_AUDIENCES=app.puzzleduel.puzzleDuelMobile.staging
```

Do not include the production Bundle ID. Empty audiences keep Apple fail-closed (`PROVIDER_CONFIG_MISSING` / HTTP 503 `AUTH_UNAVAILABLE`). Google audiences stay unchanged.

Native identity-token verification does **not** require a Services ID, web callback, or Apple private key.

Apple nonce: `sign_in_with_apple` 6.1.4 copies the Dart nonce into the native request unchanged. The staging client sends SHA-256 hex of the server challenge nonce to Apple and keeps the raw nonce on `POST /v1/auth/providers/continue`. Backend Apple verification still requires the hashed claim; raw nonce is rejected. Google nonce behavior is unchanged.

2026-12-21 nonce-fix IPA: SHA `e734103fb3094605ddea6b62e507a5af7a41d40c`, distribution run https://github.com/puzzle-duel/puzzle-duel-client/actions/runs/50790764738. Signed IPA verified and uploaded as Firebase release `0uheklvr4u5q8`. Group distribute to `pzd-owner-uat` remains HTTP 404 until that alias exists in `puzzle-duel-staging`. Other groups are not used.

2026-12-21 owner-approved staging deploy: backend `version/0.0.8` SHA `5e207739a2463ffa9cd4ec5d28436e3736df3f32`, CD https://github.com/puzzle-duel/puzzle-duel-backend/actions/runs/50781251469. Live Apple `POST /v1/auth/providers/challenge` HTTP 201; Inspector https://github.com/puzzle-duel/puzzle-duel-backend/actions/runs/50781607181 recorded `AUTH_CHALLENGE_ISSUED`. Production Bundle ID remains rejected. Physical iPhone Apple Login UAT is still required before PZD-69 PASS. Do not take a new iOS build for this backend fix; retry Sign in with Apple on the already installed **Puzzle Duel Staging** app.

## Account deletion / Apple token revocation — production release gate

Account deletion and Apple token revocation are **not** implemented. They need an Apple private key, token exchange, and revoke call. This is a separate production release gate. Do not invent client success or commit `.p8` material.

## Ad Hoc IPA / Firebase App Distribution

```sh
cd apps/mobile
# Build/export only:
PZD_ADHOC_PROVISIONING_PROFILE=/absolute/path/staging-adhoc.mobileprovision \
  bash scripts/ios_staging_adhoc_distribution.sh

# Distribute only after explicit owner approval:
PZD_OWNER_DISTRIBUTE=1 \
PZD_FIREBASE_TESTER_GROUP='<group>' \
PZD_ADHOC_PROVISIONING_PROFILE=/absolute/path/staging-adhoc.mobileprovision \
  bash scripts/ios_staging_adhoc_distribution.sh --distribute
```

The script refuses upload unless `PZD_OWNER_DISTRIBUTE=1`. Marketing version is read only from `apps/mobile/pubspec.yaml` (`0.0.9`). Release notes come from `docs/releases/<version>.json` at the build commit; see `docs/staging/PZD-70-JIRA-RELEASE-NOTES.md`. Signed distribution allocates `CFBundleVersion` as `max(Firebase iOS buildVersion) + 1`; a marketing version change does not reset the counter. Parallel workflows, other branches and reruns share the global concurrency group `pzd-ios-firebase-staging-distribute` and re-query Firebase so they cannot reuse or decrease a build number. Flutter `--build-name` / `--build-number` and Xcode archive `FLUTTER_BUILD_NAME` / `FLUTTER_BUILD_NUMBER` / `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` stay aligned. Before upload the script verifies the IPA Bundle ID, staging Firebase App ID, compiled staging backend origin, compiled Google test ad units, Sign in with Apple entitlement, Google OAuth URL scheme, Ad Hoc profile (`get-task-allow=false`, Team ID, Bundle ID, ProvisionedDevices, expiration), Apple Distribution code signature, staging sample AdMob App ID, `CFBundleShortVersionString` and `CFBundleVersion`. A production Bundle ID or legacy Firebase App ID cannot be uploaded. Missing Distribution certificate or Ad Hoc profile is reported as BLOCKED; existing certificates are never revoked.

## Tester UDID / profile refresh runbook

1. Collect the tester device UDID (Finder / Apple Configurator). Do not paste secrets.
2. Register the UDID on Apple Developer team `EB54J4K29W`.
3. Enable Sign in with Apple on App ID `app.puzzleduel.puzzleDuelMobile.staging`.
4. Regenerate the **Ad Hoc** profile for that Bundle ID so it includes the new UDID and `com.apple.developer.applesignin`.
5. Download the profile; set `PZD_ADHOC_PROVISIONING_PROFILE`.
6. Rebuild the Ad Hoc IPA with the script above.
7. Distribute only after owner approval, with the tester group parameter.
8. Confirm the installed app is **Puzzle Duel Staging** and the previous production-bundle app is still present.

## GitHub Actions owner UAT distribution

Owner UAT dağıtımı `workflow_dispatch` ile yapılır. PR push’ları tester dağıtımı yapmaz.

1. GitHub → Actions → **PZD-69 iOS Firebase staging distribution** → Run workflow.
2. Branch: `version/<marketing version>`. Feature-branch preview notes are not distribution authority.
3. Tester group: `internal-testers`.
4. `owner_approved_distribute=true` for this package only.
5. Alternatif: **PZD-52 Native Firebase and release verification** → `distribute_ios_owner_uat=true` and `owner_approved_distribute=true`.
6. Do not re-run a previous approved workflow to publish another package.

Environment: `pzd-ios-staging`. Firebase App ID: `1:450107669068:ios:86859a85eb442fc77052e9`.

Gerekli environment secrets:
- `PZD_IOS_DISTRIBUTION_P12_BASE64`
- `PZD_IOS_DISTRIBUTION_P12_PASSWORD`
- `PZD_IOS_STAGING_ADHOC_PROFILE_BASE64`
- `PZD_FIREBASE_SERVICE_ACCOUNT_JSON` — mevcut Android staging service account ile aynı yetkili credential. Secret değeri loglanmaz ve Git’e yazılmaz.

Eksik secret varsa job `BLOCKED` olur ve Firebase upload yapılmaz. IPA doğrulaması başarısızsa upload yapılmaz.

Firebase App Distribution grubu `internal-testers` `puzzle-duel-staging` içinde mevcut olmalıdır. Grup yoksa paket yüklenebilir, ancak tester dağıtımı HTTP 404 ile durur. Diğer gruplara otomatik düşülmez. Release notes `version`, `build`, `sha` ve `branch` içerir.

Android staging dağıtımı aynı pubspec marketing version değerini kullanır ve `versionCode` değerini Firebase Android `max(buildVersion) + 1` olarak ayırır. PZD-70 sonrası Android Firebase yüklemesi `version/**` push ile başlamaz; owner `workflow_dispatch` ve `owner_approved_distribute=true` gerekir. `pzd-android-staging` environment ref kısıtı değişmedi.

2026-12-21 versioning IPA: SHA `ee0b187e217fba16d38fa28a982d175fdc143d15`, distribution run https://github.com/puzzle-duel/puzzle-duel-client/actions/runs/50806730383. Signed IPA verified as `0.0.8 (2)` and uploaded as Firebase release `4d25hvbhggel0`. Group distribute to `internal-testers` succeeded. Physical iPhone UAT is still required before PZD-69 PASS.

`PZD_FIREBASE_SERVICE_ACCOUNT_JSON` `pzd-ios-staging` environment’ında mevcuttur. Secret değeri loglanmaz ve Git’e yazılmaz.

## Current Mac signing observation (2026-12-20 evening)

- Valid identity: Apple Development and Apple Distribution for team `EB54J4K29W`.
- Staging Ad Hoc profile `Puzzle Duel Staging Ad Hoc` exists for `app.puzzleduel.puzzleDuelMobile.staging` with Sign in with Apple and `get-task-allow=false`.
- Production-bundle development profile still lacks Sign in with Apple; local signed device install remains a separate owner profile refresh.
- Do not revoke the current certificates.
