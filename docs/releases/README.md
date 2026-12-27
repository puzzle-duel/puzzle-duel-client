# Puzzle Duel release manifests

Each marketing version has one tracked manifest: `docs/releases/<version>.json`.

The staging App Distribution notes generator reads that file from the **verified Git commit of the build**. It does not call the live Jira API and does not need a Jira secret.

## Item fields

| Field | Meaning |
| --- | --- |
| `jiraId` | `PZD-<number>` |
| `titleTr` | Short Turkish tester title |
| `testerCheckTr` | Behaviour the tester can verify |
| `scope` | `client`, `backend`, or `client+backend` |
| `platforms` | `ios` and/or `android` |
| `included` | `true` only after the change is actually in this release |
| `backendStagingReady` | `true` only after the backend change is on staging |
| `commit` | Required 40-character client commit SHA for every included item |
| `backendStagingCommit` | Backend commit SHA; required when a backend item is staging-ready |
| `backendStagingEvidence` | Recorded staging deployment evidence; required when a backend item is staging-ready |
| `relistReason` | Required only when a previous-release item is intentionally listed again |
| `previousReleaseCommit` | Baseline commit of the previous marketing version |

## Rules

- Add an item only when the work is actually in the package for this marketing version.
- `included=true` is not enough. The item `commit` must be an ancestor of the build SHA and must not already belong to `previousReleaseCommit` or the previous version branch.
- Main-only, backlog and previous-release items stay out of the notes.
- Keep items cumulative for the same version. A later build must not drop earlier included items.
- Do not list the same Jira ID twice.
- Do not list backlog work, Jira Done work that is not in the package, or previous-release work without a recorded reason.
- Backend work stays hidden until `backendStagingReady` is true and staging deployment evidence is recorded.
- iOS-only or Android-only items appear only in that platform's notes.
- Incomplete 0.0.9 work, including league conversion and PZD-26 account deletion, stays out until it is actually included.

## How later tasks update the manifest

From the repository root, after the change is in the working tree:

```sh
python3 apps/mobile/scripts/pzd_update_release_manifest.py \
  --jira PZD-70 \
  --title-tr "Kısa Türkçe başlık" \
  --tester-check-tr "Testerın doğrulayacağı davranış" \
  --platforms ios,android \
  --scope client \
  --commit 0123456789abcdef0123456789abcdef01234567 \
  --included
```

Use `--replace` only to correct an existing item. Then generate notes from the commit:

```sh
python3 apps/mobile/scripts/pzd_staging_release_notes.py \
  --version "$(python3 apps/mobile/scripts/pzd_pubspec_marketing_version.py)" \
  --build 3 \
  --platform ios
```

Firebase upload still requires explicit owner approval for that package. Manifest updates are not distribution approval.

## PZD-79 release gate

Do not mark new engine complete solely from simulation or CI. Release manifest/source must include exact final Practice/Tournament/Wombo rules and generator identities, obstacle-free boards, updated tutorial, and required tests; confirm accepted PR ancestry. Owner fairness approval retains economy, not distribution approval. Both staging packages use matching release source/configuration and authorized staging epoch, with physical UAT + Log Gönder/Inspector before promotion.
