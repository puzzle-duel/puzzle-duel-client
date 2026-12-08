# PZD-64 Phase B — decision-bound wire notes

Labels: **ESTABLISHED** (safe to code as versioned candidate), **CANDIDATE** (testable; freeze gated), **OWNER GATE** (do not production-bind).

## ESTABLISHED

- Legacy `core-001.v1|v2|v3` and `gen-001.v1` unchanged.
- New ids: `core-001.v4`, `gen-001.v2`, `gameplay2.balance.v1`.
- Profile numeric targets M/occupied/specials/B/T/supply from Rev 1.1.
- Four specials in one release; Joker+Bomb first resolve milestone.
- Combo = real clear→shift waves only.
- Presentation / SFX / haptic cannot mutate ranked results.
- Keep circle/diamond colors and current yellow polygon until O2.

## CANDIDATE (implement under v4 only)

- Piece `kind` discriminator and lightning `axis`, multiplier `factor:2`.
- v4 state fields `baseMoveLimit`, `bonusCap`, `bonusGranted` (effective limit derived).
- Offers remain length 3; terminal spent representation follows v3 tagged offers, extended for unused reserve invariants (ENG-11/13).
- Score `100 * cleared * waveIndex * (hasMultiplier ? 2 : 1)`.
- Bonus table 3/4/5+ → +1/+2/+3 clamped by remaining cap.
- Special schedule windows and type-selection policy from spec §7.
- Opportunity Engine parameters from spec §8.

## OWNER GATE

- O1 scoreEpoch / PB / leaderboard mixing
- O2 yellow hexagon vs octagon
- O3 daily series composition 3E/2M/1H vs 2/2/2
- O4 balance acceptance after simulation + human UAT
- O5 energy bar not activated this revision
- O6 migration/flag/cutover/Done
- O7 final licensed audio pack

## Explicit non-actions now

- No registry publish of v4 manifests
- No badge allowlist expansion until practice v4 sync contract ready
- No XP formula change
- No celestial:true on gameplay boards
- No `golden --update` on legacy corpora
