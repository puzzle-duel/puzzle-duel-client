# PZD-65 sizing compare — Profile-like collision metrics

**Tier sample:** legendary · **Avatar:** painted MemoryImage (same face for A/B/C)  
**Production layout:** still **120 / 148** (not changed in this gate)

ProfileHero vertical rhythm used for measurement:

`16 top → 8 pad → [layout square] → 8 pad → 12 gap → nickname → 8 → level chip`

Paint canvas is assumed centered in the layout box. Overflow below layout = `max(0, (paint − layout) / 2)`.

Gap paint-bottom → nickname-top = `8 + 12 − overflow` = `20 − overflow`.

## Results (legendary)

| Mode | Layout | Paint | Photo (legendary) | Overflow below layout | Gap paint→nickname | Overlap nickname? | Gap→chip | Overlap chip? |
| --- | ---: | ---: | ---: | ---: | ---: | --- | ---: | --- |
| **A** production-equivalent | 120 | 148 | ≈68.4 | 14 | **6.0** | no | 6+nickname+8 ≈ positive | no* |
| **B** strict contain | 120 | 120 | ≈55.5 | 0 | **20.0** | no | larger | no |
| **C** alpha 104 proposal | 253 | 253 | **104** | 0 | **20.0** | no | larger | no |

\*Chip sits below nickname; with Mode A’s 6 px nickname gap the paint does not reach the chip. Negative gap would mean hard overlap.

## Interpretation for owner

| Mode | Full artwork visible? | Photo ≈104? | Nickname clearance |
| --- | --- | --- | --- |
| A (current production) | Yes (ornaments may extend 14 px past 120 box) | **No** (~68) | Tight (6 px) but no overlap |
| B | Yes inside 120 (smaller scale) | **No** (~55) | Comfortable (20 px) |
| C | Yes | **Yes** | Comfortable (20 px); column taller by +133 vs A |

Mode C is a **proposal only**. Applying it requires owner approval of the taller Profile hero.

## Visuals

Per-mode Flutter goldens (full PNG + painted avatar):

- `mode_a_prod_equiv_legendary_dark.png`
- `mode_b_strict120_legendary_dark.png`
- `mode_c_alpha253_legendary_dark.png`
- Combined strip when generated: `sizing_compare_legendary_dark.png`

Raw numbers also in `collision-metrics.json`.
