# PZD-46 — Initial implementation analysis

Status: first domain/copy milestone, not a complete feature.

## Verified baseline

Client main and version/0.0.4 start at edb72ec13cb695e129cf3825bed3de692a60d993; backend main/version/0.0.4 at 1dea9c03470dd781905c3961785fb774d258ce5d. Client source promotion #73 approved by owner with iOS CI cancelled (NOT_RUN); native staging/production Android, Flutter, Android distribution, latest PR gate passed. Backend #93 all five PR CI workflows passed; automatic staging CD 46501805609 succeeded. Fresh device/Inspector UAT remains NOT_RUN.

## Reuse and implementation findings

- PracticeFlow._maybeRecord reads priorBest before persistence and computes strict improvement. Existing PracticeResultView compares score >= deviceBest after persistence; that is not sufficient to label a new record. Capture actual prior-best status from the completed run, with scope and round fencing; do not alter persistence, ad count or badge behavior.
- PersonalRecordCardModel already has displaySource, difficulty and rules/generator metadata. deriveAllSegment preserves winning source, including Practice on ties. Use DifficultyProfile.tryParse and boardSize, not duplicate difficulty math. Caller must fence active account scope and generation. No new API needed for individual profile data at this point.
- TournamentCopy and TournamentLocale are the current app-selected TR/EN mechanism; groupedScore already implements localized grouping.
- TournamentDay exposes resultsPublished; phase completed alone is insufficient for ranked share eligibility. Inspect published result payload before writing aggregate mapping.
- TournamentLeaderboardView reads leaderboard.self and row self flags; only current-account authoritative snapshot can be shared. Inspect period/category and provisional/final contracts before binding share actions.
- No share package in pubspec.yaml; path_provider is already present. Native share dependency requires owner approval under AGENTS; prefer native platform integration if appropriate, no dependency added in this milestone.
- Existing HTTPS staging transport is not approval to use it as public invitation origin. App association/domain/store configuration and platform verification not established; no fake invitation URL.
- PZD-54 mandates scope/generation fencing and centralized Top Banner; typed LogEvent/Inspector gates remain binding. No new event codes or routes yet.
- Current milestone adds typed record data mapping and localization extension, export dimension enum, regression tests, Golden Rule and Cursor rule. No UI entry points, card renderer, native sharing, aggregate mapper, link routing or backend change yet. Next slices must implement the approved full scope with actual visual evidence and platform tests.
- No Flutter/Dart executable available in current environment. Tests written, local format/analyze/test NOT_RUN; PR CI required.
