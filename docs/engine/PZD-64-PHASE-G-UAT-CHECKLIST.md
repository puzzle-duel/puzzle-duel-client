# PZD-64 Phase G — Integrated UAT checklist

**Status:** Checklist ready. Physical device runs = **NOT_RUN** until owner staging build authorization.

## Automated (this branch)

| Check | Result |
| --- | --- |
| Dart legacy + v4 package tests | See DEVELOPMENT-HISTORY evidence |
| gen-001.v2 smoke | See package tests |
| Backend capability flag OFF default | unit test |
| Staging healthz | HTTP 200 preflight when testing |

## Physical / owner gates (NOT_RUN → block Done)

| ID | Scenario | Gate |
| --- | --- | --- |
| UAT-01 | Practice Easy: special appears, BRAVO/HARİKA, bomb+lightning chain | Owner device |
| UAT-02 | Tournament dual-account same sequence → same hash/score | Owner |
| UAT-03 | Medium/Hard budgets 4/3, bonus cap, unused reserve | Owner |
| UAT-04 | iOS + Android SFX/haptic/reduced motion/60fps | Owner + PZD-35 Android |
| UAT-05 | Legacy records/replay still load | Owner |
| OBS-01 | Guest + verified Log Gönder HTTP 201 + Inspector | Absolute no-regression |
| O1–O7 | scoreEpoch, yellow silhouette, series composition, balance, energy bar, flag/migrate, audio license | Owner decisions |

## Explicit non-claims

- No merge to main, no staging migration apply, no `PZD_GAMEPLAY2_ENABLED=true` on Oracle.
- Green CI alone ≠ Done.
