# PZD-70 — Jira-based staging release notes and owner-only Firebase distribution

Owner approval is required before merge, deploy, or any Firebase package upload.

## Golden rule

- Owner (Gökhan) açıkça paket çıkılmasını istemedikçe Firebase App Distribution'a iOS veya Android paketi yüklenmez.
- CI PASS, PR merge, Jira Done, backend staging deploy, feature branch push ve version branch push dağıtım onayı değildir.
- Firebase dağıtımı açık owner onayıyla manuel tetiklenir.
- Önceden verilen dağıtım onayı sonraki paketler için geçerli değildir.

## Existing architecture

This task extends the current staging distribution path. It does not add a second distribution system.

| Piece | Role |
| --- | --- |
| `apps/mobile/pubspec.yaml` | Marketing version source |
| `apps/mobile/scripts/pzd_next_staging_build_number.py` | Monotonic Firebase build / `versionCode` |
| `apps/mobile/scripts/pzd_staging_release_notes.py` | Shared iOS/Android notes generator |
| `docs/releases/<version>.json` | Versioned Jira release manifest |
| `.github/workflows/ios-firebase-staging.yml` | PZD-76: unsigned verify-only on PR/unapproved dispatch/rerun; owner-approved first-attempt dispatch uses one protected macOS job for preflight and signed distribution |
| `.github/workflows/android-firebase-staging.yml` | Android verify on PR/`version/**` push; distribute only on owner `workflow_dispatch` |
| `.github/workflows/pzd52-native-firebase.yml` | Native verify; iOS distribute only when `distribute_ios_owner_uat=true` |

Marketing version changes do not reset the Firebase build counter. Production signing, production Firebase fail-closed behaviour and staging/production isolation stay unchanged. Old Firebase package notes are not rewritten.

## Release notes format

```text
Puzzle Duel Staging
version=0.0.9
build=<allocated>
sha=<40-character commit>
branch=<build branch>

Test Edilecek Yenilikler
PZD-70 — Jira bazlı staging release notes ve owner onaylı Firebase dağıtımı. Yeni paketin release notes alanında version, build, sha, branch ve Test Edilecek Yenilikler listesinin göründüğünü; listede yalnızca bu sürüme gerçekten dahil işlerin Türkçe yer aldığını doğrula.
```

The generator reads `docs/releases/<version>.json` from the verified build commit. It validates version, build, SHA and branch. Duplicate or invalid Jira IDs, a missing/invalid manifest, and a version mismatch fail closed.

`included=true` is not sufficient. Each listed item needs a commit that is an ancestor of the build SHA and is not already in the previous-release baseline. Backend items also need recorded staging deployment evidence. Preview notes from a feature branch or PR merge ref are not distribution authority.

Real distribution requires `--mode distribute`: build SHA must equal checkout HEAD, version and manifest must come from that commit, `--manifest` and `PZD_RELEASE_NOTES` overrides are rejected, and the branch must be `version/<marketing version>`.

## Manifest updates for later tasks

Updating the manifest is part of the standard delivery of a development task, after the change is actually in the release tree:

```sh
python3 apps/mobile/scripts/pzd_update_release_manifest.py \
  --jira PZD-XX \
  --title-tr "Kısa Türkçe başlık" \
  --tester-check-tr "Testerın doğrulayacağı davranış" \
  --platforms ios,android \
  --scope client \
  --commit <40-character-sha> \
  --included
```

Do not add unfinished work. Do not add a backend item as tester-visible until it is on staging (`--backend-staging-ready`). Do not re-list previous-release work without a recorded reason.

## Distribution

Do not upload a package, invite testers, or dispatch a distribution workflow unless the owner explicitly requests that package.

iOS: GitHub Actions → **PZD-69 iOS Firebase staging distribution** → Run workflow with `owner_approved_distribute=true` (PZD-76 recommended single-runner path). `tester_group=internal-testers`; league opt-in must match verified staging activation and the manifest. PZD-52 with `distribute_ios_owner_uat=true` and `owner_approved_distribute=true` remains the unchanged legacy alternative; it is not the single-runner path. See [PZD-76](PZD-76-IOS-SINGLE-RUNNER.md).

Android: GitHub Actions → **PZD-49 Android Firebase staging distribution** → Run workflow with `owner_approved_distribute=true`. A `version/**` push now runs verify only.

Distribution jobs run only on the first workflow attempt. Re-running a previously approved workflow does not authorize a new package. Feature-branch and PR preview notes cannot distribute.

`pzd-android-staging` remains limited to the refs allowed by that GitHub Environment. This task does not change organization settings.

Sample notes can be generated without a signed IPA/APK:

```sh
python3 apps/mobile/scripts/test_pzd_release_notes.py
python3 apps/mobile/scripts/pzd_staging_release_notes.py \
  --version "$(python3 apps/mobile/scripts/pzd_pubspec_marketing_version.py)" \
  --build 3 \
  --platform ios
```
