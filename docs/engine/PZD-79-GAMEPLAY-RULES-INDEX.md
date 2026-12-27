# Gameplay rule documentation index — 2026-12-27

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.

Canonical: [PZD-79 final shared geometric resolver](../features/PZD-79-shared-geometric-resolver.md) (mirror in both repositories).

## Audit scope
All Markdown files at the integrated source head were inventoried in the 2026-12-27 refresh (130 client, 114 backend). Current implementation guidance has the final decision; the previous audit table below records versioned historical scope. Historical wire contracts, frozen ADRs and evidence retain original wording and version; their old rule semantics must not be applied to the new resolver. This index is the supersession map, not a declaration that every historical file was rewritten.

| Document | Treatment |
| --- | --- |
| `AGENTS.md` | Current final notice updated |
| `BLUEPRINT.md` | Current final notice updated |
| `README.md` | Current final notice updated |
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
| `docs/engine/PUZZLE-DUEL-GAMEPLAY-2.0-TECHNICAL-SPEC-v1.1.md` | Current final notice updated |
| `docs/engine/PZD-17-STATE.md` | Current final notice updated |
| `docs/engine/PZD-18-PLACEMENT.md` | Historical/reference; preserved |
| `docs/engine/PZD-19-MATCH-SHIFT.md` | Current final notice updated |
| `docs/engine/PZD-20-RESOLUTION.md` | Current final notice updated |
| `docs/engine/PZD-21-GENERATOR-DECISIONS.md` | Current final notice updated |
| `docs/engine/PZD-21-GENERATOR.md` | Current final notice updated |
| `docs/engine/PZD-39-STAGE-B-MOBILE-COMPATIBILITY.md` | Historical/reference; preserved |
| `docs/engine/PZD-39-STAGE-B-VERIFICATION.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-CELESTIAL-ASCENSION-AUDIO.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-CELESTIAL-FLOW.md` | Current final notice updated |
| `docs/engine/PZD-64-COMBO-ESCALATION-CELESTIAL-IMPACT-V2.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-CONSOLIDATION-REVIEW.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-DYNAMIC-FUN-DIRECTOR.md` | Current final notice updated |
| `docs/engine/PZD-64-GAMEPLAY2-STUDIO-UAT-CHECKLIST.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1A-PRACTICE-FEEDBACK-INTEGRATION.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1B-BALANCE-REPORT.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1B-COMBO-FRIENDLY-PRACTICE.md` | Current final notice updated |
| `docs/engine/PZD-64-PHASE-1C-PARITY-AND-FAIRNESS-REPORT.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1C-PRACTICE-RECORD-SYNC.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-1C-RANKED-DYNAMIC-FUN.md` | Current final notice updated |
| `docs/engine/PZD-64-PHASE-A-AUDIT.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHASE-G-UAT-CHECKLIST.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PHYSICAL-UAT-REMEDIATION.md` | Historical/reference; preserved |
| `docs/engine/PZD-64-PROGRESSIVE-HAPTICS.md` | Historical/reference; preserved |
| `docs/features/F01-core-and-levels.md` | Current final notice updated |
| `docs/features/PZD-74-interactive-gameplay-tutorial.md` | Current final notice updated |
| `docs/features/PZD-79-shared-geometric-resolver.md` | Canonical final normative contract + historical appendix |
| `docs/features/PZD-79-wombo-generator-phase-2.1.md` | Current final notice updated |
| `docs/features/PZD-79-wombo-hybrid-flow-and-xp.md` | Current final notice updated |
| `docs/tournament/PZD-42-GAMEPLAY-RECOVERY.md` | Historical/reference; preserved |
| `packages/puzzle_duel_rules/README.md` | Current final notice updated |

## Cross-repo release gates
- No feature flags or silent fallback. New pinned contracts and same scan/clear/shift/supply/row behavior in all three modes.
- Final comparison: 10k seeds per difficulty, both policies, 120k games, zero unsafe/missing; owner accepted existing economy; public Dart/TS receipt parity passed. Staging activation, final CI and owner UAT remain separate.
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

## 2026-12-27 final synchronization

All versioned Markdown files were inspected (client 130 including ledger; backend 114). The following current guidance files were synchronized; frozen historical fixture contracts and original evidence were deliberately preserved. Changes to existing historical notices only clarify supersession. No runtime/score changes in this documentation refresh.

- `AGENTS.md`
- `BLUEPRINT.md`
- `README.md`
- `apps/mobile/README.md`
- `apps/mobile/firebase/STAGING_BUILD.md`
- `docs/design/PREMIUM_FRAME_AND_GAMEPLAY_DESIGN_RULE.md`
- `docs/engine/PUZZLE-DUEL-GAMEPLAY-2.0-TECHNICAL-SPEC-v1.1.md`
- `docs/engine/PZD-17-STATE.md`
- `docs/engine/PZD-19-MATCH-SHIFT.md`
- `docs/engine/PZD-20-RESOLUTION.md`
- `docs/engine/PZD-21-GENERATOR-DECISIONS.md`
- `docs/engine/PZD-21-GENERATOR.md`
- `docs/engine/PZD-64-CELESTIAL-FLOW.md`
- `docs/engine/PZD-64-DYNAMIC-FUN-DIRECTOR.md`
- `docs/engine/PZD-64-PHASE-1B-COMBO-FRIENDLY-PRACTICE.md`
- `docs/engine/PZD-64-PHASE-1C-PRACTICE-RECORD-SYNC.md`
- `docs/engine/PZD-64-PHASE-1C-RANKED-DYNAMIC-FUN.md`
- `docs/engine/PZD-64-PHASE-G-UAT-CHECKLIST.md`
- `docs/features/F01-core-and-levels.md`
- `docs/features/PZD-57-TOURNAMENT-CLIENT-PREDICTION.md`
- `docs/features/PZD-74-interactive-gameplay-tutorial.md`
- `docs/features/PZD-77-scope-aware-ci.md`
- `docs/features/PZD-79-shared-geometric-resolver.md`
- `docs/features/PZD-79-wombo-generator-phase-2.1.md`
- `docs/features/PZD-79-wombo-hybrid-flow-and-xp.md`
- `docs/process/PZD-16-QUALITY-GATES.md`
- `docs/releases/README.md`
- `docs/staging/PZD-53-PERSONAL-RECORDS-UAT-CHECKLIST.md`
- `docs/staging/SERVER-CONFIG.md`
- `docs/testing/QUALITY-GATES.md`
- `packages/puzzle_duel_rules/README.md`
