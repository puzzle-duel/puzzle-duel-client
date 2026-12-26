# Gameplay rule documentation index — 2026-12-26

Owner decision (2026-12-26): new Tournament, Practice and Wombo sessions must use the same geometric pattern catalog: straight horizontal/vertical runs of at least 3; scalable filled squares, L, T, S/Z, U and plus, including rotation and reflection. No arbitrary 4+ component, isolated diagonal triple or corner triple. Match by Shape; clear unique cells, then existing directional shift and rescan. Wombo alone gets group-size and extra-move bonuses (8×8); existing Celestial spawn rows remain. Ranked retains its current score/turn economy and cannot activate until paired 10,000+ seeds per difficulty, replay parity and owner fairness approval. This is the approved target, not proof of live activation; existing versioned contracts and historical evidence must remain immutable.

Canonical: https://github.com/puzzle-duel/puzzle-duel-client/blob/feature/pzd-79-shared-pattern-resolver/docs/features/PZD-79-shared-geometric-resolver.md

## Audit scope
Each file below was read from the feature branch base; current implementation guidance marked with the new decision where relevant. Historical wire contracts, frozen ADRs and evidence retain original wording and version; their old rule semantics must not be applied to the new resolver. This index is the supersession map, not a declaration that every historical file was rewritten.

| Document | Treatment |
| --- | --- |
| `AGENTS.md` | Current target notice added |
| `BLUEPRINT.md` | Current target notice added |
| `README.md` | Current target notice added |
| `docs/architecture/PZD-14-EVIDENCE.md` | Historical/reference; preserved |
| `docs/architecture/PZD-14-GAMEPLAY-PARITY.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/PZD-10-RECONCILIATION.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/PZD-11-CONTRACT.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v1/README.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v2/README.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v3/FIXTURE-SPEC.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v3/README.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v3/canonical-v3-test-vectors.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v4/DECISION-BOUND-WIRE.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v4/README.md` | Historical/reference; preserved |
| `docs/contracts/gameplay/v4/invalid/README.md` | Historical/reference; preserved |
| `docs/engine/CORE-001-V3-ARCHITECTURE-REVIEW.md` | Historical/reference; preserved |
| `docs/engine/CORE-001-V3-BASELINE-AUDIT.md` | Historical/reference; preserved |
| `docs/engine/CORE-001-V3-IMPLEMENTATION-PLAN.md` | Historical/reference; preserved |
| `docs/engine/CORE-001-V3-TOURNAMENT-INTEGRATION.md` | Historical/reference; preserved |
| `docs/engine/PUZZLE-DUEL-GAMEPLAY-2.0-TECHNICAL-SPEC-v1.1.md` | Current target notice added |
| `docs/engine/PZD-17-STATE.md` | Current target notice added |
| `docs/engine/PZD-18-PLACEMENT.md` | Historical/reference; preserved |
| `docs/engine/PZD-19-MATCH-SHIFT.md` | Current target notice added |
| `docs/engine/PZD-20-RESOLUTION.md` | Current target notice added |
| `docs/engine/PZD-21-GENERATOR-DECISIONS.md` | Current target notice added |
| `docs/engine/PZD-21-GENERATOR.md` | Current target notice added |
| `docs/engine/PZD-39-STAGE-B-MOBILE-COMPATIBILITY.md` | Historical/reference; preserved |
| `docs/engine/PZD-39-STAGE-B-VERIFICATION.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-CELESTIAL-ASCENSION-AUDIO.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-CELESTIAL-FLOW.md` | Current target notice added |
| `docs/engine/PZD-64-COMBO-ESCALATION-CELESTIAL-IMPACT-V2.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-CONSOLIDATION-REVIEW.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-DYNAMIC-FUN-DIRECTOR.md` | Current target notice added |
| `docs/engine/PZD-64-GAMEPLAY2-STUDIO-UAT-CHECKLIST.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1A-PRACTICE-FEEDBACK-INTEGRATION.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1B-BALANCE-REPORT.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1B-COMBO-FRIENDLY-PRACTICE.md` | Current target notice added |
| `docs/engine/PZD-64-PHASE-1C-PARITY-AND-FAIRNESS-REPORT.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1C-PRACTICE-RECORD-SYNC.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1C-RANKED-DYNAMIC-FUN.md` | Current target notice added |
| `docs/engine/PZD-64-PHASE-A-AUDIT.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-G-UAT-CHECKLIST.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHYSICAL-UAT-REMEDIATION.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PROGRESSIVE-HAPTICS.md` | Historical/reference; preserved |
| `docs/features/F01-core-and-levels.md` | Current target notice added |
| `docs/features/PZD-74-interactive-gameplay-tutorial.md` | Current target notice added |
| `docs/features/PZD-79-shared-geometric-resolver.md` | Canonical candidate spec updated |
| `docs/features/PZD-79-wombo-generator-phase-2.1.md` | Current target notice added |
| `docs/features/PZD-79-wombo-hybrid-flow-and-xp.md` | Current target notice added |
| `docs/tournament/PZD-42-GAMEPLAY-RECOVERY.md` | Historical/reference; preserved |
| `packages/puzzle_duel_rules/README.md` | Current target notice added |

## Cross-repo release gates
- No feature flags or silent fallback. New pinned contracts and same scan/clear/shift/supply/row behavior in all three modes.
- Full 10k per difficulty, common-start vs full-generator cohorts, exact deterministic Dart/TS replay parity, and owner acceptance before ranked activation.
- Verify all approved UI/tutorial, scoring, offline XP, diagnostics and physical UAT before release. No staging DB reset/deploy in this checkpoint.

## Additional architecture/design audit
- `docs/adr/ADR-E01-core-001-v3-natural-terminal.md` — reviewed; underlying historical contract/design preserved.
- `docs/contracts/generator/gen-001.v1/AUDIT.md` — reviewed; underlying historical contract/design preserved.
- `docs/contracts/generator/gen-001.v1/README.md` — reviewed; underlying historical contract/design preserved.
- `docs/design/PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md` — reviewed; underlying historical contract/design preserved.
- `docs/design/game_board/celestial/practice/README.md` — reviewed; underlying historical contract/design preserved.
- `docs/features/PZD-57-TOURNAMENT-CLIENT-PREDICTION.md` — reviewed; underlying historical contract/design preserved.
- `docs/tournament/PZD-43-OFFLINE-PERFORMANCE-GATE.md` — reviewed; underlying historical contract/design preserved.
- `.cursor/rules/premium-frame-gameplay-design.mdc` — reviewed; underlying historical contract/design preserved.
