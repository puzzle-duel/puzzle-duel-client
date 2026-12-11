# core-001.v4 / gen-001.v2 — Gameplay 2.0 contract (Phase B)

**Status:** Draft contract under PZD-64. **Not** production-activated. Legacy `v1`/`v2`/`v3` and `gen-001.v1` bytes remain authoritative and immutable.  
**Baseline:** client `2bb5500e…`, backend `051bae8c…` (`version/0.0.6`).  
**Binding inputs:** `docs/engine/PUZZLE-DUEL-GAMEPLAY-2.0-TECHNICAL-SPEC-v1.1.md`, Phase A audit `docs/engine/PZD-64-PHASE-A-AUDIT.md`, `docs/design/PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md`.

## Identities

| ID | Meaning | Activation |
| --- | --- | --- |
| `core-001.v4` | Rules / resolve / terminal / offers for Gameplay 2.0 | Registry + capability + owner cutover |
| `gen-001.v2` | Generator with special schedule + opportunity selection | Same |
| `gameplay2.balance.v1` | Immutable balance config hash input | Frozen after sim/owner review |

Do **not** confuse with UAT content version `pzd-42-v4`.

## Established product targets (Rev 1.1)

| Profile | Board | Base moves M | Occupied | Obstacles | Planned specials | Bonus cap B | Max T=M+B | Supply T+2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| easy | 5 | 25 | 10 | 1 | 5 | 8 | 33 | 35 |
| medium | 6 | 22 | 15 | 2 | 4 | 6 | 28 | 30 |
| hard | 7 | 20 | 22 | 4 | 3 | 5 | 25 | 27 |

Daily series composition today is **3 easy / 2 medium / 1 hard** (see Phase A). Composition change is owner gate O3.

## Piece kinds (candidate wire — schema review C7)

```json
{"kind":"normal","shape":"circle","direction":"right"}
{"kind":"wild","direction":"up"}
{"kind":"bomb","shape":"diamond","direction":"left"}
{"kind":"lightning","shape":"triangle","direction":"down","axis":"horizontal"}
{"kind":"multiplier","shape":"circle","direction":"right","factor":2}
```

Unknown kind/axis/shape → fail-closed. Never inject these into v1–v3 payloads.

## Fixture plan (ENG / GEN ids from spec §16)

Phase B seeds machine-checkable JSON under `fixtures/` and `invalid/`. Executable Dart/TS runners land in Phase C.

Priority order for first runnable goldens:

1. **ENG-01** legacy regression harness still green (no v4 required).
2. **ENG-04 / ENG-05** Joker + Bomb (first engine milestone).
3. **ENG-06 / ENG-07 / ENG-08** Lightning, chains, multiplier.
4. **ENG-13 / GEN-02** bonus grants, caps, unused reserve, supply indices.
5. **PAR-01** Dart↔TS parity on the same bytes.

## Non-goals of this folder

- No ranked publish, flag ON, or migration apply.
- No rewriting of `docs/contracts/gameplay/v{1,2,3}` or `gen-001.v1` checksums.
- No claiming PASS for physical UAT / Log Gönder / 10k sims from contract drafts alone.
