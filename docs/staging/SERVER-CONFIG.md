# Puzzle Duel iOS staging — server and local-build runbook

## PZD-79 final game epoch — staging release preflight (2026-12-27)

Source candidate is integrated; **not a live activation or deployment authorization**. No game-feature flag added. New Practice/Wombo use final identities without product opt-in; Tournament is server-authoritative. The existing staging-only exact version pin must be `PZD_RANKED_CELESTIAL_FLOW_RULES=core-001.v3.celestial-flow.geometric.v2` with `PZD_RANKED_CELESTIAL_FLOW_FROM_UTC_DATE` an operator-authorized UTC Monday. Preserve `PZD_RUNTIME_PROFILE=staging`, `PZD_STAGING_TOURNAMENT_ENABLED=true`, production deny and TLS/auth/observability protections. Prepare seven homogeneous unpinned days (42 private row plans) using the reviewed whole-week preparation tool **before** enabling the epoch; do not overwrite pinned days or strip existing obstacles from stored snapshots. If an active/pinned week prevents cutover, record blocker and request explicit owner decision; no unauthorized reset. Wombo v4 requires staging migrations 0019 (Wombo completion/append-only grants) then 0020 (v4 replay uniqueness), both applied and verified **before backend deployment**. The backend CD checks the actual applied SQL checksum and live schema for every required migration; a missing/failed/skipped gate prevents deployment. Do not build UAT packages before a verified backend deployment and the separately authorized ranked epoch preparation/activation. Verify actual client capability/board contract, zero obstacles, all three modes, exact proof/receipt and Log Gönder 201 + reportId / Inspector on both device packages, same source/configuration. Distribution/manual migration/deploy approvals are separate.

**Updated:** 2026-11-28  
**Environment:** staging / `version/0.0.2`  
**Authoritative infrastructure reference:** [Backend Oracle server config](https://github.com/puzzle-duel/puzzle-duel-backend/blob/version/0.0.2/docs/staging/SERVER-CONFIG.md)

> **DO NOT ASK FOR THE ORACLE IP AGAIN:** `84.13.66.211` (`forest-dash-vnic`). This IP is **not** a verified HTTPS API URL. **DO NOT** send the owner to the historical offline Easy / Medium / Hard home. Only the backend-backed tournament/leaderboard shell is acceptable.

## Known infrastructure values

| Setting | Actual / recorded value |
| --- | --- |
| Oracle VM | `forest-dash-vnic` |
| Oracle public IPv4 | **`84.13.66.211`** |
| SSH account | `pzd-staging` |
| Backend runtime | Node 26, `pzd-staging.service` |
| Backend listener | **`127.0.0.1:8787` on Oracle only**, not from Mac/iPhone |
| Database | PostgreSQL 18 / isolated DB `pzd_staging` |
| Auto CD | Backend `version/**` push via `puzzle-duel-backend/.github/workflows/staging-cd.yml`. Current staging release: `version/0.0.9` @ `9dd4b4428714695bc0cd57c6cd9afe21c84320ac` (PZD-73 code from merge `8088b4dfbd48a0610d73e9f47d57cb6da6aae715`; CD 51153170386 healthy). PZD-69 Apple audience `PZD_STAGING_APPLE_AUDIENCES=app.puzzleduel.puzzleDuelMobile.staging` is enabled by authorized CD; production Bundle ID is rejected. Historical deployment had league enabled; current source has no league switch. Latest owner-approved iOS staging package: `0.0.9 (5)`, client `e5232e5451f33963e7ed95f67a235490db0ec463`, Firebase release `463felcdahra0`. |
| Client marketing version | `apps/mobile/pubspec.yaml` is the single source; current value `0.0.10`. Signed staging build numbers / Android `versionCode` are allocated as Firebase `max(buildVersion) + 1` and do not reset when the marketing version changes. Firebase App Distribution requires explicit owner approval for each package; see `docs/staging/PZD-70-JIRA-RELEASE-NOTES.md`. |
| iOS local build | Physical iPhone ID `00008160-001C5C993E80000A` |
| iOS branch | `puzzle-duel-client/version/0.0.2` |
| iOS launch entrypoint | `apps/mobile/lib/main.dart` → `TournamentUatApp` exclusively |
| Firebase staging project | `puzzle-duel-staging` |
| iOS Firebase resource flag | `PZD_STAGING_FIREBASE=1` |
| App diagnostics | `PZD_FIREBASE_CONFIGURED=true`, `PZD_DIAGNOSTIC_ENV=staging`, `PZD_STAGING_DIAGNOSTICS=true` |
| Backend diagnostic log | `/home/pzd-staging/pzd-staging/http-diagnostics.log` on Oracle |
| Proposed hostname in legacy code/contracts | `staging.puzzle-duel.app` — **NOT VERIFIED WORKING** |

## Actual Oracle HTTPS hostname (operator Caddyfile, 2026-11-22)

**Configured Caddy hostname:** `84-13-66-211.sslip.io` → `127.0.0.1:8787`. Oracle IPv4 remains `84.13.66.211`. Forest Dash is separately hosted on `:80` / port `3001` and must not be modified.

**Verified external Flutter API origin:** `https://84-13-66-211.sslip.io`. Mac HTTPS health check passed on 2026-11-22 (trusted TLS; no -k).

From Mac:
```sh
curl -i --connect-timeout 5 --max-time 12 https://84-13-66-211.sslip.io/healthz
```
Only use the candidate origin in `PZD_STAGING_BASE_URL` if the above returns HTTP 200 with valid trusted TLS (no `-k`). Example after success:
```sh
export PZD_STAGING_BASE_URL=https://84-13-66-211.sslip.io
```
The guest JWT `iss` value remains `https://staging.puzzle-duel.app` in both client and backend **as an issuer identity**; it does **not** need to match the Caddy connection origin. Do not casually rewrite it or invalidate existing guest tokens.

### External HTTPS verification — PASS (2026-11-22, Mac)

The operator ran `curl -i --connect-timeout 5 --max-time 12 https://84-13-66-211.sslip.io/healthz` **without `-k`** and obtained:

```text
HTTP/2 200
server: Caddy
content-type: application/json
x-request-id: 65fafbc00cb4ff3dc4c14bf2eeeaa713
{"status":"ok","service":"pzd-staging-bootstrap"}
```

**VERIFIED PUBLIC STAGING HTTPS ORIGIN: `https://84-13-66-211.sslip.io`**. TLS validation and the public `/healthz` route pass from Mac. This does not by itself verify guest auth, tournament endpoints, iPhone TLS, or a full cold-start UAT.

## HTTPS and auth: DO NOT PRETEND THE DOMAIN WORKS

2026-11-22 tests:
- `https://staging.puzzle-duel.app/healthz` → DNS resolution failed.
- `https://84.13.66.211/healthz` → TCP 443 connected but TLS handshake failed.
- `curl --resolve staging.puzzle-duel.app:443:84.13.66.211 https://staging.puzzle-duel.app/healthz` → TLS handshake failed.
- Oracle local backend health check succeeded via GitHub CD, but that **does not** prove external TLS or API access.

**The live Caddy hostname is known and external HTTPS health check has passed (2026-11-22).** Do not blindly substitute the Oracle IP or an invented hostname in `PZD_STAGING_BASE_URL`.

The client `GuestAuthClient` requires a valid HTTPS origin, and its `sessionVaultBinding` currently expects JWT issuer `https://staging.puzzle-duel.app`; the backend signs tokens with the same issuer. The issuer is an identity claim and can remain unchanged when the HTTPS transport uses the verified sslip.io hostname. TLS must still be valid and trusted.

The app has an intentionally **fail-closed** startup on `version/0.0.2`: missing HTTPS config or failed guest auth displays an explicit error; never silently opens offline practice. The old `presentation/home/home_screen.dart` difficulty-choice UI has been deleted on this branch. Do not change game mechanics or animations.

## Local Mac workflow (never remote build)

From the **Mac**, preserve unrelated working-tree changes; do not run destructive `git reset --hard` or stashes automatically:

```sh
cd ~/Desktop/workspace/puzzle-duel-client
git status --short
git fetch origin
git switch version/0.0.2
git pull --ff-only origin version/0.0.2
git branch --show-current
git rev-parse --short HEAD
cd apps/mobile
flutter pub get --enforce-lockfile
```

Last confirmed release commit **at initial branch verification**: `58f1d3e`; check current `origin/version/0.0.2` because commits may advance.

## Standalone on-device iOS release: no terminal dependency

**Do NOT use `flutter run --debug` or terminate an attached debug session and assume its installed app is a standalone release.** The standard local UAT workflow is to compile an iOS **release** app on the Mac, install the already-built app on the physical device, then open it **from the iPhone home screen** with the terminal detached.

Use the recorded verified transport origin `https://84-13-66-211.sslip.io`; recheck trusted TLS and HTTP 200 before each build. Never substitute the JWT issuer `https://staging.puzzle-duel.app` or the raw IP/loopback port.

```sh
cd ~/Desktop/workspace/puzzle-duel-client/apps/mobile

# Canonical staging transport origin; do not substitute the JWT issuer.
export PZD_STAGING_BASE_URL=https://84-13-66-211.sslip.io
case "$PZD_STAGING_BASE_URL" in https://*) ;; *) echo 'HTTPS staging origin required'; exit 1;; esac
test "$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 5 --max-time 15 "${PZD_STAGING_BASE_URL%/}/healthz")" = 200 || exit 1

flutter pub get --enforce-lockfile

# Compile and sign LOCALLY on the Mac (do not use --no-codesign).
# Staging flavor installs as Puzzle Duel Staging
# (Bundle ID app.puzzleduel.puzzleDuelMobile.staging) beside any previous
# production-bundle install. Do not uninstall the existing app.
bash scripts/ios_staging_release_build.sh --install

# League is permanent; use the standard staging build after the matching backend deploy.

# Equivalent two-step method; do NOT use flutter run for persistent device UAT.
# bash scripts/ios_staging_release_build.sh
# flutter install --release --flavor staging -d 00008160-001C5C993E80000A
```

Google Sign-In staging helper (fails closed unless provider challenge returns 201):

```sh
cd ~/Desktop/workspace/puzzle-duel-client/apps/mobile
bash scripts/ios_staging_google_uat.sh
```

Staging Google reversed client ID URL scheme
`com.googleusercontent.apps.450107669068-b0l835r1cv1mfga7h3ovdd1hjte0tfse`
is injected into the **built** Info.plist only when `PZD_STAGING_FIREBASE=1`
(or `PZD_STAGING_GOOGLE_OAUTH=1`) by `ios/scripts/pzd_inject_staging_google_url_scheme.sh`.
Production builds must not contain that scheme. OAuth client IDs stay in dart-defines.
No Firebase Auth.


After installing, launch **Puzzle Duel from the iPhone icon**, force-quit the app, disconnect the cable / close the Mac terminal, and relaunch from the icon. Check that the **TournamentUatApp** opens (or displays a specific staging auth/connectivity error), **never** a black Flutter debug explanation, old Easy/Medium/Hard page, or indefinite blank screen. Reinstall the release over a previous debug install; do not uninstall the app casually, because guest credentials and local state might be lost.

The 2026-11-22 iOS startup fix now renders a visible **Connecting to tournament…** frame before Firebase initialization and HTTPS guest authentication, and shows a specific failure screen if initialization throws. It does not make an unconfigured HTTPS endpoint work. A physical-device cold-launch/kill/relaunch regression test is still required before marking this issue fully closed.

## Oracle diagnostics are NOT Mac commands

```sh
ssh pzd-staging@84.13.66.211
systemctl status pzd-staging.service --no-pager -l
curl -i http://127.0.0.1:8787/healthz
tail -n 50 /home/pzd-staging/pzd-staging/http-diagnostics.log
```

`127.0.0.1` on Mac is the Mac, and on Oracle is the Oracle VM. Caddy/`systemctl` checks belong on Oracle. Avoid modifying the co-resident Forest Dash service.

## Pre-build and release gates

1. Use the explicitly approved UAT branch and exact commit (normally `version/0.0.2`, or the active feature PR before merge); don't build if checkout or pull failed.
2. `main.dart` must launch only `TournamentUatApp`. Never revert to the historic offline shell.
3. A valid HTTPS origin must work from the Mac and iPhone; `/healthz` should return 2xx. Verify guest auth and tournament/leaderboard independently.
4. Existing Firebase staging configuration and dSYM upload must be verified independently; avoid claiming symbolication complete because a build succeeded.
5. Preserve all board rules, game engine and animation appearance. No production deployment.

## Recording changes

When HTTPS ingress is actually fixed, add the **tested exact HTTPS origin**, certificate/issuer decision, and verification date here and in the backend canonical server config. No password, token or private key may be committed.

## Mandatory operational guard (owner, 2026-11-28)
Before giving ANY build, login, troubleshooting or deployment instruction, read this runbook and `docs/DEVELOPMENT-HISTORY.md` from the actual target ref. Use the documented release recipe including both Google OAuth client IDs and Firebase flags. The issuer is not the transport endpoint. Do not ask for the known IP again. A failed preflight blocks the build; diagnose via GitHub Actions/Inspector, not direct Oracle SSH (historical commands above are reference only, not authorization). Never treat historical health evidence as a current check.

## Tournament session TTL and device registration (2026-12-02)

Two different credentials are required:

- Account access token (`Authorization: Bearer`). Profile, badges, personal records, weekly calendar, public profile settings and Log Gönder use this and do not need a tournament session. Public profile calls must not enter tournament-session recovery. Client flag `PZD_PUBLIC_PROFILE_ENABLED` defaults off. **2026-12-06 scope:** provider photo only (Google OIDC `picture` URL when consent allows); no gallery/bundled avatar selection/upload. Obsolete `PZD_AVATAR_UGC_ENABLED` stays unset; legacy avatar endpoints are retired server-side (`410 AVATAR_RETIRED`). Neutral person icon when no photo. Visibility terms wording must cover provider photo + revocation. Moderator accounts and final visibility terms version stay owner-gated.
- Tournament session secret (`x-pzd-session-secret`). Leaderboards, series board/results and writer mutations use this in addition to the bearer.

Source default maximum session TTL is `1_800_000` ms (30 minutes), capped by the access-token expiry. `PZD_UAT_SESSION_TTL_MS` applies only when `PZD_SAME_DEVICE_RECOVERY_ENABLED=true`. The in-repo staging workflow does not set either variable. This hotfix does not change TTL. A lock of about 15 minutes fails when the session was already near that cap or the renewal timer did not run while suspended. The client now replaces an expired readable session before leaderboard reads. It does not mint a new session under an active playing/transition writer, and it does not replay commands.

`POST /v1/tournament/devices/register` returns HTTP 404 `NOT_FOUND` when same-device recovery is not opted in (`sameDeviceRecovery` is null). That is the application response, not an ingress miss: the Inspector route is `tournament_device_register`, which is assigned only after the Node handler runs. Staging CD in this repo does not enable the flag. The client records `device_registration_denied` and still keeps the readable session. Do not enable the flag or widen the ingress allowlist without a separate owner activation. Signed writer recovery stays mandatory when the runtime is enabled.

GET `/v1/tournament/session` is a validation of the already-bound secret. The handler returns 401 when the secret is missing or rejected, and 200 with `playerId`, `sessionId`, `deviceId` and `expiresAtMs` and no new secret when it is valid. HTTP 404 on this route means the method is unsupported, not that the session expired. The client therefore opens a replacement session only after an explicit 401. Responses 403, 404, 429 and 5xx, and transport timeout or offline, leave the persisted secret and the account identity in place and do not POST. A replacement POST still requires a new secret plus a finite future expiry before anything is published. The candidate secret is sent only on the device-registration request. Shared session credentials, Practice identity and the renewal timer change only after that registration returns and the same account generation still owns publication. Logout, disposal or an account switch during registration does not restore or clear another account's credentials. A readable session is not writer proof: automatic recovery will not replace credentials while a gameplay writer fence is held. A malformed or mismatched session response is a failed recovery. Its observed HTTP status stays in diagnostics, and the protected read that was waiting is not treated as HTTP 2xx. Leaderboard rows are not replaced by that failure. The replacement POST uses the originating read's trace id. Each HTTP call keeps its own request id. A second read that joins the same recovery keeps its own trace and records a join event instead of pretending it started the POST.


## Optional Profile / Progression visual UAT (2026-12-07)

The following client compile-time flags default to **OFF** and must be explicitly included when an owner-approved staging build is intended to exercise the PZD-61 own-profile preview and PZD-63 progression presentation:

- `--dart-define=PZD_PUBLIC_PROFILE_ENABLED=true` — selects `OwnPublicIdentityCard` / shared `ProfileHero` and exposes the **Önizle** action for a verified account. Without it, `PlayerProfileScreen` falls back to the legacy `_ProfileHeader`; the public-profile preview is not shown.
- `--dart-define=PZD_PLAYER_PROGRESSION_ENABLED=true` — enables parsing and presentation of progression data (level, XP and the currently wired production frame). Without it, `ProfileHero` uses the neutral photo surround and does not show level/XP.

**PZD-73 (2026-12-22):** League Leaderboard and Summit share one layout skeleton and open a read-only public profile sheet from `GET /v1/players/{publicId}/profile`. Additive `competition` fields require the matching backend deploy. The current player stays in their real rank row with nickname and `Sen`. The pinned self card appears only when that player is outside the displayed page, and it uses the enriched standings row, not an unenriched `self` object. No new client env flag. Guest ranked/profile access stays closed. Public XP totals remain omitted.

These are **client build flags only**. They do not activate or change the backend progression runtime flag, migration 0014, LIVE_SINCE, XP awards, or data. Before UAT, verify the current staging backend runtime through the authorized deployment/inspection workflow; do not rely on historical runtime state. Keep all OAuth, Firebase, HTTPS health-preflight, and diagnostic requirements above.

**PZD-65 Artwork V2:** owner-approved edge-repaired RGBA frames in `apps/mobile/assets/level_frames/` (SHA-256 in `PZD-65_ARTWORK_MANIFEST.md` / `LevelFrameAssetCatalog`) are the production source. Do not crop/recolor/redraw. `ProfileFrame` / earned `BadgeMedallion` frames use `LevelFrameAssetCatalog` + `Image.asset` (`BoxFit.contain`). **Owner Option C (Profile Hero):** outer/paint **253**, inscribed photo **104**. **Compact/leaderboard stays 36**. Profile Own/Public/Preview use shared `ProfileCelestialBackdrop` (`assets/branding/celestial_clouds.webp`) — clouds only; not applied to leaderboard rows or gameplay. See `docs/design/PZD-65-FINAL-ARTWORK-GEOMETRY.md`. Staging `LevelFrameStudioScreen` shows **Artwork V2** production frames on celestial / navy / black / light surfaces. A visual UAT build **must** include both `PZD_PUBLIC_PROFILE_ENABLED=true` and `PZD_PLAYER_PROGRESSION_ENABLED=true`.

**Missing level on profile (staging RCA, 2026-12-08):** Deployed backend `version/0.0.5` @ `9d9dad9` (PR #96) returns `progression: null` for successful no-row reads when the runtime flag is ON. Client previously treated that as unavailable and hid Level/XP. Client now distinguishes **absent key** (unavailable) from **explicit null** (canonical Level 1 / 0 XP per progression-001.v1), matching backend PR #97 (`fix/PZD-63-uat-remediation`, still OPEN / undeployed). Do not claim backend PR #97 is live until separately merged + CD healthy. These client flags still do not activate backend progression runtime, migration 0014, or LIVE_SINCE.

## PZD-64 Phase 1C — ranked Dynamic Fun Tournament (2026-12-10, default OFF)

Server-only activation; the client needs no new dart-define. Backend env (staging profile only; `NODE_ENV=production` always denies):

- `PZD_RUNTIME_PROFILE=staging`
- `PZD_RANKED_DYNAMIC_FUN_RULES=core-001.v3.dynamic-fun.v1` (exact pin; any other value = OFF)
- `PZD_RANKED_DYNAMIC_FUN_FROM_UTC_DATE=<UTC Monday YYYY-MM-DD>` (non-Monday = OFF; Monday cutover keeps daily/weekly leaderboards single-epoch)

Only new, unpinned UTC days ≥ the cutover get the Dynamic Fun manifest; pinned days never regenerate or mix. Independent of `PZD_GAMEPLAY2_ENABLED`. No schema migration. Clients send `x-pzd-ranked-rules: core-001.v3,core-001.v3.dynamic-fun.v1` on `/v1/tournament/*`; a Dynamic Fun day answers legacy clients with **426 `CLIENT_UPGRADE_REQUIRED`** on claim (no claim row written) and board GET. `CLIENT_UPGRADE_REQUIRED` is an allowlisted safe diagnostic error code on both sides. Tournament Celestial cues follow the existing client `PZD_PRACTICE_CELESTIAL_FEEDBACK` (staging ON, production OFF) and apply only to Dynamic Fun series. Production remains OFF; activation, deploy and timer changes require explicit owner approval. Detail: `docs/engine/PZD-64-PHASE-1C-RANKED-DYNAMIC-FUN.md`.

## PZD-64 Phase 1C — Dynamic Fun Practice record sync (2026-12-10)

- No new env flag. Backend `practiceRecordIdentityPolicy()` accepts Dynamic Fun
  Practice records (`core-001.v2` + `gen-001.practice-combo.dynamic-fun.v1`)
  only when `PZD_RUNTIME_PROFILE=staging` and `NODE_ENV` is not production;
  everything else is legacy-only (`gen-001.v1`). No migration (same
  `player_personal_best` PK); no staging DB reset.
- Practice sync `200` gains additive `rejections[]`
  (`UNSUPPORTED_RECORD_IDENTITY`); structural errors stay whole-batch `400`.
- Safe diagnostic code `PRACTICE_RECORD_REJECTED` (backend `SAFE_ERROR_CODES`,
  Inspector `allowed_codes`, client report allowlist).
- Spec: `docs/engine/PZD-64-PHASE-1C-PRACTICE-RECORD-SYNC.md`.

**PZD-79 owner update (2027-01-01, paired candidate only):** The Summit list contains only the top 20 verified active players in the highest populated active tier, including across groups. No outsider pin, lower-tier fill or pagination. The earlier PZD-73 pinned self behavior remains for League standings only. The owner-approved Wombo v6 durable proof flow and ranked verification queue return privacy-safe capacity codes; existing correlation/report transport and account fences remain mandatory. No staging endpoint, env, package or deployment change is authorized by this source update. Real CI and physical staging UAT are separate gates.
