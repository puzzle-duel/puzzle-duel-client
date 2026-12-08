# PZD-65 — 32 FAIL feature vs PR merge-base

## Merge-base verification

| Item | Value |
| --- | --- |
| Feature tip (committed) | `00b4ded` (+ uncommitted working tree) |
| PR base | `version/0.0.5` ([PR #84](https://github.com/puzzle-duel/puzzle-duel-client/pull/84)) |
| **`git merge-base HEAD origin/version/0.0.5`** | **`4b1ebb16e6067098b540bbf364c81824e855f9f2`** |
| Base log | `4b1ebb1 docs: record PZD-61 owner acceptance and release merge` |
| Ancestry | `git merge-base --is-ancestor 4b1ebb1 HEAD` → yes |

Previously used `2ce9919` is **not** the PR merge-base (it is the parent of the first PZD-65 design commit, 25 commits after `4b1ebb1`). This matrix uses the true merge-base.

## Aggregate

| Ref | Result on failing-file set |
| --- | --- |
| Feature working tree (Option C 253/104, 2026-12-08) | **+130 −32** |
| Merge-base `4b1ebb1` | **+130 −32** |

**Intersection:** 32/32 identical test identities (`BOTH_FAIL`). 0 feature-only, 0 base-only. Goldens not muted or reclassified. Option C production layout did not change this set.

**Refresh log (Option C):** `/tmp/pzd65-32-fail-feature-option-c.txt` · TSV `/tmp/pzd65-fail-compare-option-c.tsv`

## Per-test matrix

| Status | Test file | Test name | Feature | Merge-base `4b1ebb1` | Failure class (feature) |
| --- | --- | --- | --- | --- | --- |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens 3 shapes × 4 directions real-scale board and tray family | FAIL | FAIL | Pixel test failed, 2.21%, 10594px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 5x5 Direction.down | FAIL | FAIL | Pixel test failed, 0.56%, 2696px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 5x5 Direction.left | FAIL | FAIL | Pixel test failed, 0.26%, 1241px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 5x5 Direction.right | FAIL | FAIL | Pixel test failed, 6.74%, 10621px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 5x5 Direction.up | FAIL | FAIL | Pixel test failed, 0.72%, 3470px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 6x6 Direction.down | FAIL | FAIL | Pixel test failed, 0.26%, 1245px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 6x6 Direction.left | FAIL | FAIL | Pixel test failed, 0.19%, 934px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 6x6 Direction.right | FAIL | FAIL | Pixel test failed, 0.26%, 1245px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 6x6 Direction.up | FAIL | FAIL | Pixel test failed, 0.26%, 1244px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 7x7 Direction.down | FAIL | FAIL | Pixel test failed, 0.20%, 939px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 7x7 Direction.left | FAIL | FAIL | Pixel test failed, 3.96%, 27739px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 7x7 Direction.right | FAIL | FAIL | Pixel test failed, 0.20%, 937px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle 7x7 Direction.up | FAIL | FAIL | Pixel test failed, 0.20%, 937px diff detected. |
| BOTH_FAIL | `test/presentation/piece_glyph_triangle_arrow_test.dart` | direction family goldens triangle directions strip | FAIL | FAIL | Pixel test failed, |
| BOTH_FAIL | `test/presentation/pzd47_premium_shapes_test.dart` | 12 direction combinations — goldens direction matrix strip 3×4 | FAIL | FAIL | Pixel test failed, 2.69%, 2941px diff detected. |
| BOTH_FAIL | `test/presentation/pzd47_premium_shapes_test.dart` | 12 direction combinations — goldens triangle_down | FAIL | FAIL | Pixel test failed, 0.56%, 2705px diff detected. |
| BOTH_FAIL | `test/presentation/pzd47_premium_shapes_test.dart` | 12 direction combinations — goldens triangle_left | FAIL | FAIL | Pixel test failed, 5.29%, 5776px diff detected. |
| BOTH_FAIL | `test/presentation/pzd47_premium_shapes_test.dart` | 12 direction combinations — goldens triangle_right | FAIL | FAIL | Pixel test failed, 0.72%, 3470px diff detected. |
| BOTH_FAIL | `test/presentation/pzd47_premium_shapes_test.dart` | 12 direction combinations — goldens triangle_up | FAIL | FAIL | ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════ |
| BOTH_FAIL | `test/tournament/weekly_hub_screenshot_test.dart` | RC visual goldens: guest + verified calendar | FAIL | FAIL | Pixel test failed, 0.56%, 2694px diff detected. |
| BOTH_FAIL | `test/visual/pzd23_screenshot_capture_test.dart` | capture easy medium hard boards | FAIL | FAIL | Pixel test failed, |
| BOTH_FAIL | `test/visual/pzd23_screenshot_capture_test.dart` | capture home menu | FAIL | FAIL | Pixel test failed, |
| BOTH_FAIL | `test/visual/pzd23_screenshot_capture_test.dart` | capture resolving and end overlay | FAIL | FAIL | Pixel test failed, |
| BOTH_FAIL | `test/visual/pzd23_screenshot_capture_test.dart` | capture selected offer | FAIL | FAIL | ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════ |
| BOTH_FAIL | `test/visual/pzd42_surface_capture_test.dart` | home tournament available | FAIL | FAIL | ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════ |
| BOTH_FAIL | `test/visual/pzd42_surface_capture_test.dart` | leaderboard daily | FAIL | FAIL | (see log) |
| BOTH_FAIL | `test/visual/pzd42_surface_capture_test.dart` | leaderboard empty | FAIL | FAIL | ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════ |
| BOTH_FAIL | `test/visual/pzd42_surface_capture_test.dart` | leaderboard weekly with one verified player | FAIL | FAIL | Pixel test failed, 1.43%, 4720px |
| BOTH_FAIL | `test/visual/pzd42_surface_capture_test.dart` | leaderboard weekly with several verified players | FAIL | FAIL | Pixel test failed, 1.58%, 5197px |
| BOTH_FAIL | `test/visual/pzd47_uat_capture_test.dart` | uat 5x5 6x6 7x7 boards | FAIL | FAIL | ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════ |
| BOTH_FAIL | `test/visual/pzd47_uat_capture_test.dart` | uat renderer shape strip for parity | FAIL | FAIL | ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞════════════════════════════════════════════════════ |
| BOTH_FAIL | `test/visual/pzd47_uat_capture_test.dart` | uat tray selected state | FAIL | FAIL | Pixel test failed, |

## Logs

- Feature: `/tmp/pzd65-fail-repro-feature-now.txt`
- Merge-base: `/tmp/pzd65-fail-repro-mergebase.txt`
- TSV: `/tmp/pzd65-fail-compare-mergebase.tsv`
