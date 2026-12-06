# PZD-46 — Challenge & Share Golden Rule

Status: Binding owner-approved product/design scope. Implementation and visual parity are not yet verified.

## Reference artwork

Owner-approved references supplied in chat (2026-11-30); names and SHA-256 below identify the original files. They are reference-only, not production assets. The original image binaries are not yet checked into this repository.

| Reference | Filename | SHA-256 |
| --- | --- | --- |
| TR | a_clean_high_end_polished_mobile_game_share_chal.png | 9d17d1ee1ad09476468135b6b9a4d3b3288c3cdba77d00123ac9b88ab810244a |
| EN | a_clean_high_contrast_neon_accented_game_share_c.png | 0ce6fff9de975ece81ad86acbb33546e71e01fbf91243af32cc7fbf21df3691a |
| Responsive | a_sleek_high_idelity_ui_design_presentation_mocku.png | 0f30d0471c0b66345d9c439d56af1ee6ef0411f86d817ebce9beaf386eac4d5b |

## Visual contract

- Two families: Tournament aggregate and individual Record/Score. Preserve the approved composition: canonical brand, mode icon, localized headline, decorative 3x3 arrangement, large score, factual metadata and CTA artwork.
- Use GameTokens dark neutral navy/slate. Color emphasis belongs to the real pieces; no colored backgrounds, color floods or heavy glow. Do not replace existing branding.
- Reuse PieceGlyph / PiecePainter / PremiumPieceRenderer and existing optical tiers and normalized gameplay padding. Green circle, purple diamond, golden flat-top hexagon (wire Shape.triangle); no alternate shape geometry or material. The decorative board is artwork, not a game snapshot or 3x3 playable mode.
- Keep actual share controls outside artwork, no ads or device chrome in export. Artwork CTA is not a clickable link.
- Story 1080x1920 default, Post 1080x1350, Feed 1200x675. Uniform preview fitting by constraints, SafeArea and scroll fallback; no model detection or device-density dependent export. No clipping/overflow. Verify TR/EN, large scores, compact SE and large Pro Max/Android constraints, accessibility scaling and actual exported dimensions.
- Use existing TournamentLocale/TournamentCopy, including groupedScore. Never hardcode production text or scores into images. TR/EN wording: Turnuvada kozlarını paylaş! / Duel in the tournament!; Rekorumu geçebilir misin? / Can you beat my record?; Skorumu geçebilir misin? / Can you beat my score?
- Do not redesign or change gameplay, existing rendering, animations, rules, auth, ads, badge award or settlement behavior.

## Data and entry points

Exactly five entry points: Practice results (guest/offline supported), published Tournament results, Profile All/Practice/Tournament records, own daily leaderboard, own weekly leaderboard. Use one shared pipeline; normal result is not a record, compare against known previous best. Profile preserves displaySource and board size; a Tournament subgame record is not aggregate. Ranked result and rank must come from existing authoritative publication; omit missing rank. Weekly provisional status must not appear FINAL. Account scope/generation and single-flight checked at every async boundary. No other-player shares.

## Invitations and delivery

Version-aware allowlisted HTTPS destinations only; never put secrets/private account or session IDs in URLs; link cannot create an official attempt or bypass auth. Preserve active-week catch-up, daily cutoff and immutable FINAL. Practice invitation targets board size, no shared seed/1v1/referral. No fake links or unapproved domain, signing or store config. Image-only share remains possible; external verification is BLOCKED if unavailable. Native share capability and link-copy fallback; no guarantee every receiver supports image+text. Existing typed diagnostics and centralized feedback; PZD-54 and Inspector release gates apply.

## Validation and review

Golden comparisons must be produced by actual Flutter widgets, not generated prototype screenshots. Record actual CI, visual evidence, iOS/Android smoke and owner UAT, PASS/FAIL/NOT_RUN/BLOCKED. No merge into version/0.0.4 until owner UAT acceptance. No production release. See Jira PZD-46 for complete approved scope and tests.

## Owner UAT visual corrections (2026-12-01)

- Share artwork header uses the separate transparent 256×256 RGBA `assets/branding/share_logo_transparent.png` cutout derived from the existing approved app icon. No white/light square; preserve the original pieces and trophy. Launcher icons (light/dark and Android) remain unchanged. Preview and export use the same asset.
- Profile: all difficulty record cards use one layout with the share action on the right, vertically centered alongside the score/metadata block, never a dedicated extra row. The visible share icon and the Practice/Tournament source label above it must have the same trailing inset (right edges in TR/EN), not the same center. Keep the 48×48 logical-pixel touch target; align the glyph inside it rather than shrinking the target. Retain existing colors/provenance.
- Daily/weekly leaderboard: own rank card share icon lives inside the top-right header, not as a separate external row. Do not alter eligibility, scores, ranking or ads.

- Leaderboard layout stability: reserve the 48×48 header share slot whether sharing is eligible or not, with no invisible tappable action. Both daily and weekly use the shared rank card; during a refresh retaining self, card height and following content position remain identical. Empty/loading states retain a responsive score-body sizing reference without exposing invented values. No fixed overall card height; long accessibility text may grow naturally.

## Phased delivery (owner 2026-12-01)

Image sharing is the version/0.0.4 scope of PZD-46. Real invitation URLs, Copy Link, Universal Links, Android App Links, landing/store fallback and their specific tests are deferred to PZD-60 backlog. Existing release gates remain binding.
