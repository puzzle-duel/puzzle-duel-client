# PZD-57 — Tournament client prediction & bounded command queue

## Goal

Remove HTTP round-trip from the Tournament animation-start critical path while keeping the backend sole authority for scores, progression, rewards and rankings.

## Feature flag

| Build | Behavior |
| --- | --- |
| Default / RC / production | `PZD_TOURNAMENT_PREDICTION` unset → **OFF** → existing wait-for-POST pipeline |
| Staging UAT | `--dart-define=PZD_TOURNAMENT_PREDICTION=true` → predict → animate → FIFO queue (max 3) → reconcile |

Rollback: rebuild without the define (or set `false`). No backend contract change required.

## Architecture

1. **Predicted presentation** vs **confirmed `board` metadata** (server envelope).
2. Local `applyMove` (existing engine) arms the same `AnimationScript` path as Practice.
3. Command enqueued with stable idempotency key, expected revision, writer generation, scope epochs, predicted post-state.
4. FIFO dispatch: one HTTP POST in flight; next sent only after authoritative confirm.
5. Confirm compares authoritative state to **that command's** prediction; matching → no re-animation/SFX/haptic; mismatch/reject → drop dependents + settle to server.
6. Timeout (status 0) ≠ rejection; journal + idempotent retry.
7. Practice never enables the prediction hooks.

## Guards preserved

PZD-54 account isolation, PZD-55 week-bound resume / no cross-subgame until queue drained, PZD-56 badges, writer fencing, hard cutoff, Log Gönder / Crash Test / Inspector correlation.

## PZD-79 final ranked boundary

Final ranked public wire exposes four visible rows only. An accepted server receipt is the authoritative final move/score; do not predict unknown private rows, future pieces, supply or score from incomplete data. Client capability header declares the exact final rules identity alongside historical supported versions; incompatible contracts fail closed. Existing preview/animation is presentation-only, not ranking authority.
