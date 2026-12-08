# PZD-63 — Staging migration 0014 readiness plan (version/0.0.5)

**Status (2026-12-07):** Migration 0014 was applied once on `pzd_staging`; the Action transaction committed, and the owner subsequently reported independent read-only verification PASS for the exact applied checksum. **Do not reapply 0014.**  
**Last owner-confirmed runtime:** `PZD_PLAYER_PROGRESSION_ENABLED=true`, `PZD_PLAYER_PROGRESSION_LIVE_SINCE_MS=1796632637016` (2026-12-07 11:31+03); re-read before any further activation change.  
**Still outstanding:** restore rehearsal, historical backfill decision/action, final artwork/device UAT, Log Gönder/Inspector on the exact current client build, final merge/deploy approval. 
**Target release line:** `version/0.0.5`  
**Feature PRs (do not open new PRs):** backend #96, client #83  
**Canonical ledger:** client `docs/DEVELOPMENT-HISTORY.md`  
**Related:** `docs/staging/PZD-63-MIGRATION-AND-BACKFILL.md`, `docs/staging/REUSABLE-MIGRATIONS.md`, `docs/architecture/PZD-63-DB-MINIMUM-COST-ANALYSIS.md`, client `docs/staging/STAGING-OBSERVABILITY-RELEASE-GATE.md`

---

## 1. Migration inventory

| ID | File pair | Role |
| --- | --- | --- |
| 0001–0013 | `migrations/staging/NNNN_*.sql` + `.verify.sql` | Prior staging migrations (immutable once applied) |
| **0014** | `0014_player_progression.sql` + `0014_player_progression.verify.sql` | PZD-63 Alternative B: `player_progression`, `player_progression_award` (global PK + immutable receipt), `player_progression_live_recovery` |

**Actual staging evidence:** migration apply run `47775088142` committed the 0014 transaction and created a private backup whose archive listing passed. The Action's post-commit verify step reported failure because the verify SQL did not emit the runner-required literal `PASS`; this was an output-contract failure, not evidence that the DDL rolled back. Owner then performed a separate read-only verification transaction with `pzd_staging_migrate` / `SET ROLE pzd_migration_owner`, exact checksum `afa98618a360f62a71ee34688b056cbeec82d47543fac0ffd6204e2c33d89190`, and reported schema/history/grants PASS with ROLLBACK. No second apply was run. The permanent verify-only runner repair remains separate; never retry apply to clear the historical failed Action.

---

## 2. Database roles and grants

| Role | Purpose | 0014 expectation |
| --- | --- | --- |
| `pzd_migration_owner` | NOLOGIN DDL owner (SET ROLE from migrator login) | Creates tables/indexes/comments |
| Migrator login | Non-superuser; SET ROLE owner | Runs plan/apply via Action only |
| Backup login | Full consistent `pg_dump -Fc` | Pre-apply archive; not app runtime |
| `pzd_app_runtime` | App DML | Projection: `SELECT, INSERT, UPDATE`; awards: `SELECT, INSERT` only (no UPDATE/DELETE); live recovery: `SELECT, INSERT, UPDATE, DELETE` |

Verify SQL asserts grant shape and **rejects** award UPDATE/DELETE for runtime. Negative grant covered in PG suite.

---

## 3. Backup and restore safety

Per `REUSABLE-MIGRATIONS.md` / `staging-db-migrations.yml`:

1. **plan** (non-mutating) on exact `version/M.m.p` ref containing 0014.
2. **apply** creates full custom-format backup under `/home/pzd-staging/pzd-staging/backups/db/` (mode 0600, adjacent checksum) **before** DDL; never upload archive to GitHub artifacts.
3. DDL + checksum ledger commit in **one** transaction; failure aborts TX.
4. Post-commit verify failure is reported; runner does **not** destructive auto-rollback.
5. Backup archive listing passed on apply run 47775088142. Operator restore rehearsal on an isolated disposable PG instance remains **NOT_RUN**; archive listability is not a restore PASS.

Rollback if needed after apply (owner-approved only):

1. Keep flag OFF (default) — no awards/API enrichment.
2. Drop tables only with explicit data-loss approval (order: live_recovery → award → progression).

---

## 4. Migration runner branch policy

- Workflow: `.github/workflows/staging-db-migrations.yml`
- Environment: **`pzd-staging-migrations`** (not `pzd-staging` CD)
- Ref gate: exact `refs/heads/version/MAJOR.MINOR.PATCH` only (`version/0.0.5` for this feature)
- Refused: `main`, tags, feature branches, wildcards
- Apply confirmation must be exactly: `APPLY pzd_staging 0014_player_progression`
- Required environment reviewers / no self-approval where configured

**Implication:** 0014 SQL must land on `version/0.0.5` via owner-approved merge of backend #96 **before** plan/apply. Feature branch alone cannot run the Action.

---

## 5. Plan / apply / verify sequence (ordered)

| Step | Action | Mutates DB? | Owner gate |
| --- | --- | --- | --- |
| A | Merge backend #96 (+ client #83 if release-coupled) into `version/0.0.5` | No DB | Explicit merge approval |
| B | `workflow_dispatch` **plan** `0014_player_progression` on `version/0.0.5` | No | Reviewers |
| C | Confirm plan PASS (checksum, PG18, `pzd_staging`, roles, backup config) | No | Operator |
| D | Separate **apply** with exact confirmation string | **Yes** | Explicit apply approval |
| E | Verify SQL PASS (global PK, receipt columns, grants, recovery table) | Read | Record evidence |
| F | Optional recovery-preflight / health checks | No | Operator |
| G | **Do not** set progression flags yet | — | Separate activation gate |

Never combine apply with flag ON or backfill in the same approval.

---

## 6. Feature flag and LIVE_SINCE activation plan

| Variable | Default | Role |
| --- | --- | --- |
| `PZD_PLAYER_PROGRESSION_ENABLED` | unset/false | Gates awards, API enrichment, outbox insert, drain grants |
| `PZD_PLAYER_PROGRESSION_LIVE_SINCE_MS` | unset | Positive SafeInteger fence for **missing-award sweep only** |

**Preflight helper:** `assertProgressionLiveActivationReady(env)` — requires flag ON **and** positive LIVE_SINCE. Use before runtime activation; not required for DDL.

**Last owner-confirmed activation evidence (2026-12-07 11:31+03):** activation preflight returned `ok:true`; process environment verified `PZD_PLAYER_PROGRESSION_ENABLED=true` and `PZD_PLAYER_PROGRESSION_LIVE_SINCE_MS=1796632637016`; service active; loopback and trusted public HTTPS health PASS. This is an owner-provided snapshot, not a fresh read in this close-out. Do not toggle or advance the fence without a separate decision.

**Activation sequence (historical; already performed once):**

1. Deploy/restart code that includes PZD-63 with flags still OFF.
2. Set `PZD_PLAYER_PROGRESSION_LIVE_SINCE_MS=<activation_epoch_ms>` (re-enable instant).
3. Set `PZD_PLAYER_PROGRESSION_ENABLED=true`.
4. Restart staging service; confirm privacy-safe `progression_live_recovery_batch` diagnostics.
5. Smoke: one trusted F2-B completion → +100 XP exactly-once; flag OFF path unchanged for guests.

**Disable / re-enable:**

- OFF: no writes/sweep/drain grants; existing outbox rows **remain**.
- Re-ON with new LIVE_SINCE: OFF-window completions are **not** swept; **already-queued** outbox still drains (pending XP preserved).
- Historical backfill (`backfillOfficialSeriesXpBatch`) remains a **separate** owner-gated entrypoint — never auto on deploy.

---

## 7. DB storage and query performance measurements

Estimates (Alternative B) live in `docs/architecture/PZD-63-DB-MINIMUM-COST-ANALYSIS.md` (receipt BIGINT + live recovery outbox included).

**Measurements (owner-provided, staging TEMP benchmark; not end-to-end):** 10k progression / 100k award / 10k recovery synthetic TEMP tables; table+index sizes 1560 KiB / 30 MiB / 1528 KiB. 50-ID batch lookup 0.277 ms, due queue 50-row lookup 0.059 ms, ledger insert 0.236 ms, projection upsert 0.092 ms, combined SQL statement execution 0.328 ms. These do not measure transaction commit, WAL, concurrency, or trusted F2-B end-to-end latency.

**Still NOT_RUN / required before broad release:**

| Measurement | Method | Gate |
| --- | --- | --- |
| EXPLAIN (ANALYZE, BUFFERS) award insert + projection upsert | Staging after 0014, synthetic series | Operator |
| EXPLAIN public/leaderboard progression join (50-row page) | Staging | Operator |
| Live recovery due-index scan under quarantine backlog | Staging | Operator |
| Table/index size samples | `pg_total_relation_size` on three tables | Operator |
| p95 award path under concurrent F2-B | Load/script — privacy-safe | Optional |

Do not claim measured PASS from CI unit/PG functional tests alone.

---

## 8. Physical UAT and Log Gönder / Inspector

Binding: client `docs/staging/STAGING-OBSERVABILITY-RELEASE-GATE.md`. **Absolute no-regression** for Log Gönder.

| Scenario | Expectation | Status until run |
| --- | --- | --- |
| Flag OFF build | Neutral PZD-61 frames; no XP banner; guest/practice offline OK | NOT_RUN |
| Flag ON + fence | Official series → +100 once; banner once; profile/leaderboard frame | NOT_RUN |
| Kill/relaunch / A→B→A | No duplicate banner for same `sourceType\|sourceId` | NOT_RUN |
| Log Gönder | HTTP **201** + nonempty `reportId`; Inspector Request ID correlation | NOT_RUN |
| Crash Test (staging) | Visible; honest Firebase state | NOT_RUN |
| Auth lifecycle | Guest, verified, logout, switch — no cross-account XP/banner leak | NOT_RUN |

Green CI ≠ UAT PASS.

---

## 9. Explicit non-goals (this plan)

- No economy / frame / API contract redesign
- No architecture change beyond Alternative B already in 0014
- No SSH apply, no production migration, no unpaid historical auto-backfill
- No merge/deploy/flag ON without separate owner approval

---

## 10. Approval checklist (copy to Jira when requesting gates)

- [ ] Backend #96 + client #83 CI green on exact HEADs
- [ ] Owner merge approval → `version/0.0.5`
- [ ] Owner plan approval → `0014_player_progression`
- [x] Owner-approved staging apply executed once (run 47775088142; transaction COMMITTED)
- [x] Owner-reported read-only verify PASS for exact applied checksum (10928); original Action stdout-contract failure retained as historical evidence
- [ ] Permanent read-only verify-only runner repair (no apply retry)
- [ ] Measured EXPLAIN / size samples recorded (or accepted deferral)
- [x] Owner staging activation performed once (last confirmed ON + LIVE_SINCE 1796632637016; re-read before any change)
- [ ] Physical UAT + Log Gönder/Inspector PASS on exact current build (NOT_RUN)
- [ ] Historical backfill decision (run / defer / never) recorded
