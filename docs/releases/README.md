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
| `commit` | Optional 40-character commit SHA |

## Rules

- Add an item only when the work is actually in the package for this marketing version.
- Keep items cumulative for the same version. A later build must not drop earlier included items.
- Do not list the same Jira ID twice.
- Do not list backlog work, Jira Done work that is not in the package, or previous-release work without a recorded reason.
- Backend work stays hidden until `backendStagingReady` is true.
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
