# PZD-76 — iOS Firebase staging: single-runner dispatch

Date: 2026-12-23 · Target: `version/0.0.9` · [Jira PZD-76](https://puzzle-duel-app.atlassian.net/browse/PZD-76) · Status: implementation / PR verification, not released.

## RCA
The dedicated `ios-firebase-staging.yml` previously allocated a macos-15 runner for verify, then another runner for distribute. On 2026-12-23 owner-approved dispatch 51277271839 at `8250f879fd8c0b6f5a5df510920adcea663de4be` ended failure; verify job 158396050905 cancelled without runner/steps, distribute job 158404475307 skipped. No signed build or upload. Runner availability and organization concurrency remain external constraints; no exact time saving is claimed.

## Decision
Use two **mutually exclusive** job definitions. PR, unapproved dispatch, and rerun (attempt > 1) run only verify, without protected environment or secrets. Approved first-attempt manual dispatch runs only distribute on a single macos-15 allocation. A failed preflight blocks subsequent steps. The signed job retains the existing pzd-ios-staging environment, pinned checkout/Flutter actions, group concurrency and cancellation false. Timeout 125 minutes preserves the combined previous 55 + 70 budget. Same checkout for all stages.

The shared CI shell gate retains pub get lock, Python version/notes/league regression tests, analyze, targeted iOS isolation and AdMob Flutter tests, release notes preview, script/ID checks. For signed dispatch, validate event/attempt/owner/group, version ref, exact checkout SHA, league safety gate and real manifest ancestry before loading signing/Firebase credentials. The unsigned build/Info.plist/compiler checks remain on verify-only. The distribution path does not run the *additional* unsigned verify build: the existing signed script runs canonical staging compile, archive/export, real version/build/bundle/Firebase/AdMob/OAuth/signature/entitlements/profile/compiled config checks, then re-verifies the exported IPA immediately before upload. A failed gate stops upload. No changes to that signed script or its fallback/cleanup, TLS, Firebase App ID, tester group, flags, build-number or release-notes generator.

## Scope and safety
No Flutter/Dart application, auth, gameplay, league lifecycle, diagnostics, backend, production/Android, Firebase environment, signing secrets or settings changes. PZD-52 legacy native verification/alternate dispatch untouched; the dedicated PZD-69 path is recommended. No new dependencies. The branch is not a new package authorization; PR/CI cannot distribute. The user-facing release manifest is unchanged: PZD-76 affects CI only, not tester-visible mobile functionality. Current failed run was not restarted. New package needs explicit owner distribution approval.

## Validation
- New static workflow and isolated shell-preflight tests: 8 PASS using test doubles for Flutter/git and non-network fixture commands. Covers job guards, absence of secrets on verify, ordering, wrong identity/ref/attempt/group, failure propagation, unchanged IPA checks.
- Existing PZD-71 gate: 5 PASS; selected original PZD-70 static distribution/production checks and PZD staging version/build-number tests: 9 PASS. Executed in isolated reconstructed test fixture, not a full repository checkout.
- Bash syntax and local YAML parse PASS. No Flutter/Xcode toolchain in test execution environment; full release-notes ancestry suite, Flutter analyze/test, unsigned iOS CI and actual signed archive/export are not local PASS. Normal PR verify CI will run the full existing quality gates.
- Physical iPhone UAT, Log Gönder HTTP 201 + reportId and Inspector, signed Firebase distribution on the new architecture: NOT_RUN. No merge/production deploy/upload authorized by development approval.

Next: PR review/CI, owner UAT approval and merge. Separate approval for each Firebase package.

### CI correction (2026-12-23)
Initial PR #106 PZD-52 job 158408056160 logged 1160 passed / 1 failed / 178 skipped. The existing Dart isolation test searched the YAML for the release-notes command after extracting it to the shared script. Updated the regression to check both workflow preflight paths and actual script preview/distribute commands; no workflow/signing/quality gate relaxed. 16 literal assertions checked locally; Flutter unavailable locally, actual test rerun on new PR SHA pending.
