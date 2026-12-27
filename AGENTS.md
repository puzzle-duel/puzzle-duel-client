# AGENTS.md — Puzzle Duel Client (binding for coding agents)

> **PZD-71 owner decision (2026-12-27):** League is the permanent competition presentation and lifecycle. No build-time, runtime or test override can disable it. New client navigation uses League standings and Summit only. Historical global leaderboard APIs/replay remain version-compatible, not alternative product screens. Keep verified-account, schema, staging/production and per-package distribution safety gates; do not conflate them with a product switch.

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.


## MANDATORY FIRST STEP — project action ledger (owner 2026-11-28)
Before ANY Puzzle Duel action (including read-only review, user-facing build commands, troubleshooting, Jira or GitHub operations), read `docs/DEVELOPMENT-HISTORY.md`, `docs/staging/SERVER-CONFIG.md` and relevant accepted decisions from the actual target ref. After each meaningful action append its outcome, evidence, decisions, tests and next step to the ledger. This is mandatory for all agents, including ChatGPT and Cursor. Verify existing approved UX and regressions before changing anything; do not resurrect removed behaviors. Staging transport is **https://84-13-66-211.sslip.io** (Oracle **84.13.66.211**); **https://staging.puzzle-duel.app is the JWT issuer, not the API transport**. Never give build instructions without the runbook's trusted TLS health preflight and complete OAuth/Firebase flags. No direct Oracle SSH, unapproved merge/deploy, destructive reset or data wipe.

### Mandatory ordered workflow — GOLDEN RULE 0
1. Read `docs/DEVELOPMENT-HISTORY.md`.
2. Read `docs/staging/SERVER-CONFIG.md`.
3. Check prior product decisions and developments, including the observability contract.
4. Verify the planned action does not regress accepted behavior.
5. **ABSOLUTE NO-REGRESSION — Log Gönder (UAT):** No action or change may negatively impact manual diagnostic upload, its visibility, authorized guest/verified-account operation, HTTP 201 + reportId delivery, or Request ID / Report ID Inspector correlation. Before every change assess impact; after every development run applicable regression tests and verify end-to-end on staging before merge/release/Done. FAIL or NOT_RUN blocks acceptance; green CI alone is insufficient. Never bypass authentication, redaction, or production isolation; never fake success. If a regression is found, prioritize restoring diagnostics before unrelated work.
6. Record outcomes, changes, tests and decisions in the ledger after the action.

## Authority and scope
Read `BLUEPRINT.md`, relevant `docs/features/` and `docs/adr/` before modifying code. This repo is ONLY the iOS/Android client; the backend belongs to `puzzle-duel-backend`.
Priority: explicit owner instructions > accepted product blueprint/ADRs > feature spec > code conventions. If contradictory, STOP and ask; **never silently choose**.
Only ADRs with Status: Accepted are binding architecture choices. Proposed ADRs require approval; no assumption that a framework/library decision was accepted.

## Immutable gameplay until approved
Implement the final PZD-79 contract above for new sessions. Keep placement-first arrow move, unique union clear, simultaneous one-cell post-clear movement, cascading ×wave score and FIFO rows. No arbitrary 4+ clear, fixed obstacles, new boosts, traffic skin, or unapproved rule changes. Monster Tournament remains prototype/post-MVP; Wombo Combo is the approved 8×8 mode. Ranked games share exact pinned seeds/configs and rule version. Historical CORE-001 semantics apply only to their own versions.

## Engineering restrictions
- Prefer deterministic pure Dart gameplay logic, no animation/Flutter state in scoring engine.
- UI animation cannot affect engine state, placements, outcomes or scoring. Guard rapid taps and navigation during resolution.
- Accessibility: shapes not just colors, focus/readable labels, contrast, reduced motion, screen sizes.
- Never hardcode live secrets, credentials, backend prod URLs or tokens. Never commit .env or signing keys.
- Guest start and free play remain available offline. Do not gate first play behind authentication or an ad.
- No ads in gameplay; show only at approved boundaries with consent/age gating. Never invent 2-game frequency.
- Backend is source of truth for ranked score; never use local score as confirmed rank.
- No third-party assets with unclear commercial license; no club logos/names or implied endorsement.

## Mandatory observability reading gate — EVERY development task
Before planning or editing any screen, route, API call, error handling, CI, Firebase or staging code, **MUST READ** `docs/staging/STAGING-OBSERVABILITY-RELEASE-GATE.md` and `docs/staging/SERVER-CONFIG.md`. The observability guide is binding for all client features (not just release): screen/important action breadcrumbs, HTTP start/completed/failed with the same 32-hex `x-request-id`, Firebase Crashlytics custom logs, Report ID/Request ID Inspector, redaction and honest NOT_RUN gates. All changes must document instrumentation impact and tests. If the feature needs a new diagnostic event code or report field, update client/backend contract and inspector together; never bypass allowlists or log secrets. No changes to game mechanics/animations under a logging task. Gökhan/Serap named-player enrollment was reverted; do not recreate it to satisfy logging.

## Workflow / quality gates
Before code: cite feature ID, impacted blueprint rules, ADRs and test plan. Make minimum scoped diff. Provide unit tests for each ruleset change, widget/e2e tests for relevant UX, and contract/golden fixture parity with backend. Run formatting/lint/tests and report exact results; do not claim unrun tests passed.
Do NOT push to main, merge PR, modify organization settings, deploy or publish without explicit approval. Ask before adding dependencies, analytics SDKs, IAP or changing auth/privacy.
Before promoting any `version/*` branch, list every owner-accepted feature PR for that release and verify each PR head commit is an ancestor of the candidate release tip (`git merge-base --is-ancestor <pr-head> <version-tip>`). Green CI alone is not sufficient evidence of release completeness.

## RC PRE-FLIGHT — every feature (owner 2026-11-28)
Binding for every development milestone. Record completion in `docs/DEVELOPMENT-HISTORY.md`. Device-only checks stay NOT_RUN until owner UAT; never auto-PASS them. Happy-path-only delivery is forbidden.

1. Mandatory MD gate completed (ledger, SERVER-CONFIG, observability, feature ADR/specs).
2. Full relevant regression matrix (auth, Practice, Tournament, Profile, notifications, observability, gameplay invariants when in scope).
3. Client/backend contract parity for any new/changed event, errorCode, route, or schema field.
4. Database migration + runtime grant parity when persistence changes (plan/verify via authorized Actions only; no direct Oracle SSH).
5. Authentication lifecycle: guest, verified login, logout, switch, kill/relaunch, stale response fencing.
6. Logging compatibility: Log Gönder HTTP 201 + reportId, Inspector correlation, Crashlytics breadcrumbs; schema allowlist intact.
7. Account isolation: no cross-account presentation or pending-sync leakage.
8. CI status on the final source SHA (skipped ≠ PASS).
9. Staging verification via authorized Actions/Inspector when applicable.
10. Existing feature behavior verified; no gameplay/animation regressions under non-gameplay tasks.
11. RC review: races, async ownership, stale responses, error handling, missing permissions, schema drift, offline/network, security boundaries, observability/UX regressions.
12. Ledger updated with evidence; Turkish development summary delivered to owner + Jira.
13. **Release completeness:** Before promoting a version branch, list every accepted feature PR for that version and verify each PR head is an ancestor of the version tip (`git merge-base --is-ancestor`). Green CI on the version branch does not prove an omitted PR was included. Record the ancestry check in `docs/DEVELOPMENT-HISTORY.md`. Do not promote, merge onward, or mark the release complete while an accepted feature is absent.

## Mandatory post-development summary (GOLDEN RULE)
After every meaningful milestone, implementation, bug fix, refactor, or review remediation, deliver a development summary to the owner **in Turkish** (keep file names and technical identifiers in English) and record the same summary on the corresponding Jira issue. The summary must cover: what changed, why, how it works, files, impact, decisions, executed tests with actual results, GitHub branch/SHA/PR/CI, Jira status/comments, remaining work, next step, and whether owner action is required. Do not treat a milestone as complete until this summary is delivered. Providing a summary does not by itself require stopping for approval unless a real approval gate was reached. All future agents must read and follow this rule before starting development.

## GOLDEN RULES — Account isolation & notifications (PZD-54)
Binding detail: `docs/architecture/PZD-54-ACCOUNT-ISOLATION-AND-NOTIFICATIONS.md`.

1. **Single Notification Presenter** — All transient user feedback uses `AppTopBannerHost` / `presentAppFeedback` (info/warning/success). No SnackBar/Toast parallel channels. Banner lifecycle identity is generation/epoch, not message text.
2. **Strict Account State Isolation** — Account-scoped tournament presentation and async completions must not cross logout or account-switch boundaries; fence with scope/generation.
3. **Observability** — Auth transitions, invalidation, stale rejection, and banner lifecycle remain privacy-safe `LogEvent` diagnostics.
4. **UX Copy Consistency** — User-facing messages must be concise, accurate, actionable, and reflect actual product behavior. Never imply restrictions, charges or entitlements that do not exist. Authentication requirements must not be presented as monetization requirements.

## GOLDEN RULES — Premium Frame & Gameplay Visual Identity (PZD-63/65 → PZD-64)

**Mandatory before PZD-64 or any frame, badge, backdrop, board, piece, combo, animation or game-feel change:** read [`docs/design/PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md`](docs/design/PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md), the Artwork V2 manifest and final geometry. Production uses owner-approved exact PNGs: Profile Hero 253/104, compact 36, shared earned badge frame family with unchanged centers/thresholds, single static celestial backdrop for non-gameplay. Older frame candidates/Option A production dimensions are historical only. Preserve normal piece identity and board/tray geometry; resolve yellow octagon vs current hexagon with owner before changing it. PZD-64 style sheets and actual-size visual evidence require owner approval before final new artwork wiring; no gameplay/economy changes inferred from this design rule.

## GOLDEN RULES — Firebase App Distribution (PZD-70)
Binding detail: [`docs/releases/README.md`](docs/releases/README.md) and [`docs/staging/PZD-70-JIRA-RELEASE-NOTES.md`](docs/staging/PZD-70-JIRA-RELEASE-NOTES.md). Cursor rule: `.cursor/rules/firebase-app-distribution.mdc`.

1. Owner (Gökhan) açıkça paket çıkılmasını istemedikçe Firebase App Distribution'a iOS veya Android paketi yüklenmeyecek.
2. CI PASS dağıtım onayı değildir. PR merge edilmesi dağıtım onayı değildir. Jira task'ının Done olması dağıtım onayı değildir. Backend staging deploy edilmesi mobil paket dağıtım onayı değildir.
3. Feature branch veya version branch push işlemi kendiliğinden Firebase dağıtımı başlatmamalı. Firebase dağıtımı açık owner onayıyla manuel tetiklenmeli.
4. Önceden verilen bir dağıtım onayı sonraki paketler için geçerli sayılmamalı.
5. Release notes, ilgili build'in doğrulanmış Git commit'indeki `docs/releases/<version>.json` manifestinden üretilir. Mobil dağıtım canlı Jira API erişimine veya yeni bir Jira secret'ına bağlanmaz.

## GOLDEN RULES — Badge Evolution & Prestige (PZD-56)
Binding visual contract: [`docs/design/BADGE_EVOLUTION_DESIGN_RULE.md`](docs/design/BADGE_EVOLUTION_DESIGN_RULE.md). Cursor rule: `.cursor/rules/badge-evolution-design.mdc`.

**Every developer and AI coding agent MUST read the canonical badge design document before modifying any badge-related implementation** (catalogue, painters, profile badge UI, Studio, award logic, thresholds, golden tests).

1. Owner-approved Badge Evolution centers, thresholds and chrome are canonical; earned outer frame uses the later PZD-65 Artwork V2 shared exact PNG overlay (locked remains vector). Never redesign, simplify, replace, or substitute Material Icons / emoji / unapproved PNG medals.
2. Preserve existing badge identities and earned progress (especially `on_time`); never reset counts or grant competitive advantages; prestige is earned, never purchased.
3. Separate identity, eligibility, earned count, prestige resolution, palette, shared frame, and center artwork. Seven centers × six frames = 42 combinations; do not hand-maintain 42 bitmaps.
4. Account isolation and guest sync follow PZD-54 / established linking; competitive badges remain backend-authoritative; Studio never mutates real achievement state.

# PZD-77 — scope-aware CI (owner mandate)

- Before development, classify real changed paths and choose only relevant local tests; do not infer from Jira labels or PR title. Pure visual Flutter work belongs in the client repo and must not cause a backend PR, backend load test, native build or package dispatch.
- UI fast path is deliberately narrow: the checked-in CI scope allowlist, UI tests/assets, feature/design notes and release manifest metadata. Full Flutter analyze/test and release metadata checks remain. Rules package changes run Dart format/analyze/test on release and main PRs. Auth, diagnostics, gameplay engine, native SDK/config, API/DB, CI policy and unknown/mixed changes require full applicable checks.
- Backend docs/isolated advance Inspector changes use the fast path; the independent Inspector workflow still runs for Inspector edits. Any server runtime, migration, contract, test or unknown change uses the full backend suite. Release promotion (version branch as head), version pushes where already configured and manual full verification retain existing gates.
- Only poll relevant checks for the final SHA. Do not rerun pending jobs, repeat PASS tests or wait on unrelated nonrequired jobs; investigate a concrete failure only. Superseded PR verification can cancel, but do not cancel protected package/deploy or unrelated active work. SKIPPED/NOT_RUN is never PASS.
- Never bypass branch protection, owner UAT/Log Gönder and Inspector, or release quality gates. No Firebase upload without explicit per-package owner approval; no unapproved deploy/merge. No production or staging secrets on PRs.

## GOLDEN RULE — Approved release features are not optional (owner 2026-12-26)

- A feature approved for the current release is part of the product. Do not add or retain a build/runtime feature switch that can revert it to an older approved or rejected behavior. Remove obsolete feature defines, defaults, workflow inputs and fallback paths as part of the integration; do not solve a rollback by passing `true` in one build recipe. Test-only injection may remain for historical replay and regression fixtures; never expose it as a product switch.
- Base new release-scoped integration on the exact current `version/*` release tip and restore any separately approved pending design commits explicitly. Verify each accepted product feature and UI flow against the latest approved source and device acceptance; green CI alone is not release completeness. Do not use an older main-based isolated prototype as a UAT candidate.
- Owner 2026-12-27 superseding decision: all new modes pin the final obstacle-free V2 resolver and exact generator identities in `docs/features/PZD-79-shared-geometric-resolver.md`. Ranked fairness is approved with unchanged economy; authoritative replay parity is mandatory, and source approval is not live activation. Wombo uses `chain-0-42`, 18 initial moves and its existing group/bonus-move economy. Shared Celestial spawn rows, four-card Home V2 and latest NativeAd remain mandatory. Historical identities are immutable; no parallel legacy presentation or product feature switch.
- Staging/production identity, auth/consent/privacy, test-ad safeguards, diagnostics, server-authoritative rules negotiation, and explicit distribution approval are not optional product feature flags; preserve them. A server contract that is not available must fail safely, not mint local ranked/XP results.
- Do not mark a build UAT-ready until all approved release features are present without feature defines, shared presentation and regression suite are verified, and the unresolved checks are explicitly reported.
