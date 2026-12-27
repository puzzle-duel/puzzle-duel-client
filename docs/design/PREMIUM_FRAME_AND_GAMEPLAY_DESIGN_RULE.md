# Puzzle Duel — Premium Frame & Gameplay Visual Design Rule

**Durum:** Bağlayıcı referans — PZD-63/PZD-65 owner onaylı Artwork V2 ve Option C; PZD-64 için görsel dil aktarım sözleşmesi.  
**Tarih:** 2026-12-08. **Kaynak baseline:** client main `6f3bc9320b4292504142bfad9d256c03558bb3e0` (PR #90, version/0.0.5), PZD-65 PR #84.  
**İlgili:** [PZD-63](https://puzzle-duel-app.atlassian.net/browse/PZD-63), [PZD-65](https://puzzle-duel-app.atlassian.net/browse/PZD-65), [PZD-64](https://puzzle-duel-app.atlassian.net/browse/PZD-64).

## 1. Yetki ve güncel kaynak

Bu belge mevcut onaylı görsel tasarımın korunması ve yeni gameplay sunumunun aynı aileye ait olması içindir. PZD-64 kod/asset geliştirmesinden **önce okunması zorunlu**. Tasarım dili aktarımı yeni şekil, kural, ekonomi, renk, animasyon süresi veya özel taş davranışını tek başına onaylamaz; PZD-64 teknik şartnamesi, owner kararları ve mevcut kaynak ayrıca okunur.

- [Artwork V2 manifest](../../PZD-65_ARTWORK_MANIFEST.md): gerçek 10 RGBA PNG, WebP, intrinsic boyutlar ve SHA-256. Birebir asset kaynağı.
- [Final alpha geometry / Option C](PZD-65-FINAL-ARTWORK-GEOMETRY.md) ve [ölçümler](PZD-65-ALPHA-GEOMETRY-MEASUREMENTS.json): sayısal kaynak.
- [Badge Evolution](BADGE_EVOLUTION_DESIGN_RULE.md): badge kimlikleri, merkez çizimleri, eşikler, capsule/label ve erişilebilirlik. PZD-65 earned-frame PNG katmanı, eski outer vector-frame tarifinin güncel üretim override'ıdır; merkez/eşikler değişmez.
- [Profile prestige / preview](PROFILE_PRESTIGE_PREVIEW_DESIGN_RULE.md): shared identity/public projection/account ownership; Phase 1 ölçü ve frame sınırlamaları tarihsel.
- [Prototipler](PLAYER_LEVEL_FRAME_PROTOTYPES.md), [renderer analizi](PZD-63-FRAME-RENDERER-ARCHITECTURE.md), [eski geometry constraint](PZD-63-FRAME-GEOMETRY-CONSTRAINT.md): tarihsel karar ve reddedilen adaylar. Production için **final Artwork V2 / 253/104 / compact 36** bunların eski 120/148, 104/28 ve CustomPainter iddialarını geçersiz kılar.

## 2. Görsel DNA — Tanrıların Puzzle Oyunu

Premium görünüm bir metalik gradient veya glow eklemekten ibaret değildir. Onaylı asset ailesinin ayırt edici özelliği okunabilir ana siluet, katmanlı malzeme, kontrollü highlight/shadow, mücevher/kristal ve prestij arttıkça belirginleşen ornament/halo dilidir. Esas referans gerçek V2 artwork ve owner onaylı cihaz görüntüleridir; önceki konsept JPG, contact sheet ve Studio adayları production onayı değildir.

**PZD-64 için tasarım ilkeleri (yeni çizim önerileri; asset onayı değildir):**
- Siluet önce: gerçek oynanış boyutunda şekil, yön oku ve özel taş işareti ilk bakışta seçilmeli. Material depth ana formu boğmamalı.
- Katman sırası: temel form/derin gölge → bevel/facet yüzey → kontrollü kenar ışığı/specular → işlevi anlatan sembol → yalnız olay anında ışık/parçacık. Her katmanın tek amacı olsun; bağımsız ve yeniden kullanılabilir parçalar.
- Metal/kristal kalitesi: düz tek renkli generic ikon veya aşırı neon/bloom yerine hacim, temiz keskin kenar, tutarlı ışık yönü, kontrollü altın/violet/cyan vurgular. Renk kimliği ve kontrast her zaman korunur. Profil frame asset'ini taş içine yapıştırma.
- Efekt hiyerarşisi: normal taş < özel taş aktivasyonu < gerçek cascade combo; görsel şiddet gerçek engine event'ine bağlı. Sürekli ışık/partikül, sahte skor veya sahte combo yok.
- Statik UI ile hareketli gameplay ayrı sistemlerdir. Frame/badge/celestial statik kalır; board üzerindeki geçici efektler ayrı, sınırlandırılmış presentation layer'da çalışır.

## 3. Onaylı prestige ailesi (profile, 10 tier)

| Level | Wire / asset key | TR | Tasarım sözlüğü (tarihsel motif adı; gerçek PNG esas) |
| --- | --- | --- | --- |
| 1–4 | neutral | Nötr | Sade metal / bevel |
| 5–9 | bronze | Bronz | Bronz çift bant / rivet |
| 10–19 | silver | Gümüş | Gümüş katmanlı coin |
| 20–34 | gold | Altın | Altın faceted form |
| 35–49 | platinum | Platin | Twin rail / gem |
| 50–99 | diamond | Elmas | Kristal / orbit |
| 100–249 | legendary | Efsanevi | Heraldic shield / crown |
| 250–499 | mythic | Mistik | Crescent / apex gem |
| 500–999 | immortal | Ölümsüz | Halo / star flare |
| 1000+ | infinity | Sonsuzluk | Sonsuzluk ribbon / metal |

Wire ID ve minLevel: `ProfileFrameTier`. XP ve tier backend-authoritative `progression-001.v1`. Renk veya ikonla tier tahmini yok. Level cap, eşik değişikliği, satın alınabilir prestij, fake XP yok. Guest Practice-only; public projection private XP sızdırmaz. Progression flag/activation ve migration 0014 bu görsel sözleşmenin dışında.

## 4. Üretim pattern'i — shared asset catalogue + composition

| Sorumluluk | Canonical source (apps/mobile/lib/) |
| --- | --- |
| Wire tier / minLevel | progression/domain/profile_frame_tier.dart |
| Asset path, intrinsic size, alpha metadata, SHA | progression/domain/level_frame_asset_catalog.dart |
| Profil shared renderer | progression/presentation/profile_frame.dart |
| Exact RGBA overlay helper | progression/presentation/level_frame_artwork.dart |
| Earned badge composition | badges/presentation/badge_medallion.dart + badge_medallion_painter.dart |
| Tek atmosfer | presentation/widgets/arcade_backdrop.dart |
| Profil atmosfer wrapper | tournament/profile_celestial_backdrop.dart |
| Normal taş sunumu | presentation/widgets/piece_glyph.dart (PiecePainter) |
| Palette/token kaynağı | theme/game_tokens.dart |

Pattern: **domain identity → canonical catalogue/spec → shared presentational renderer → surface adapter**. State / gameplay / scoring painter içine girmez; renderer hesap sahibi değildir. Aynı görsel öğe için ikinci bağımsız painter/asset mapping veya widget fork oluşturma. Statik profile frame `RepaintBoundary` içinde; dekoratif katman `IgnorePointer`, `Image.asset`, `BoxFit.contain`, `FilterQuality.high`, `gaplessPlayback: true` (mevcut kaynak). Fotoğraf/merkez altında, exact transparent frame üstte. Semantics ve hit-test korunur.

### Profile Option C — geometry is immutable

- Own/Public/Preview aynı ProfileHero / ProfileFrame dili. Outer = layout = paint **253×253 logical px**, hedef inscribed circular photo **104 logical px**. Tam artwork görünür. `LevelFrameAssetCatalog.profileArtworkSquareFor104` ve `ProfileFrame.profilePhotoSize` referans.
- RGBA alpha > 8 ölçümü: contain scale = min(S/W, S/H); safe diameter = minApertureDiameter × scale. S@104 = 104 / minApertureDiameter × max(W,H). Worst case infinity 252.38 → ceil 253. Fotoğraf çapı min(measured aperture, 104).
- Compact leaderboard **36×36** kalır; photo aperture tier'e göre ölçülür (yaklaşık 14.83–17.57). 28 eski target; 28 + full PNG için 57.38–67.95 gerekir. Onaysız row büyütme, paint overflow, fotoğrafı zorla büyütme yok.
- Asset'leri crop/stretch/recolor/redraw, sprite sheet'e dönüştürme veya farklı PNG ile değiştirme yok. V2 edge repair mask V1 ile aynı; yeni alpha ölçümü/asset hash ve owner onayı olmadan değiştirilmez.
- Studio compare için legacy painter kalabilir; production'a eski candidate/120 layout/148 paint veya 68/20 fotoğraf dönülmez.

### Badge family

PZD-56 ayrı domain: 7 merkez × 6 prestige. Earned frame shared PNG keys bronze/silver/gold/platinum/diamond/mythic; badge mythic TR Efsanevi, profile mythic TR Mistik. Locked = muted center, **no earned PNG**. `BadgeMedallion` mevcut centerBackingAndArt → PNG overlay → chromeOnly (count capsule + localized label) katmanlarını korur; viewBox medallion center Y=103 ve inner border radius üzerinden alignment/size. Center artwork, badge IDs, eşikler, gerçek count/label değişmez. Eski PZD-56 outer vector ornament tarifi earned frame için production PNG'yi geri aldırmaz.

## 5. Celestial atmosphere / gameplay ayrımı

- Tek asset `apps/mobile/assets/branding/celestial_clouds.webp`; cloud-only, deep navy/purple ve kontrollü golden light, light/dark adaptive center scrim. Monument, heykel, ayrı frame'e bake edilmiş cloud, ikinci screen overlay, bağımsız animated cloud yok.
- `ArcadeBackdrop` default celestial:true: Home (guest/auth), Own/Public/Preview, Settings, Leaderboard, Practice difficulty, Badge/Level Studio. Static opaque base, IgnorePointer, tema uyumu; text/contrast korunur.
- Mevcut gameplay board shells varsayılanı **celestial:false** idi. 2026-12-10 owner kararı: **yalnızca Pratik oyun ekranı** mevcut `ArcadeBackdrop` celestial bulut katmanını kullanır. Turnuva oyun ekranı `celestial:false` ve legacy board/tray kromunda kalır. Taş PNG'leri ve `celestial_clouds.webp` değişmez. Yeni arka plan üretilmez.

### Practice play — original board + celestial backdrop (PZD-64, 2026-12-11)

2026-12-11 akşam owner kararı: metalik / dekoratif asset tabanlı Practice GameBoard reddedildi. Production Practice ekranı redesign öncesi orijinal tahta ve tepsi yerleşimine döner. Korunan tek yeni görsel katman Home ve Profile ile aynı `ArcadeBackdrop` + `celestial_clouds.webp` ve mevcut okunabilirlik scrim'idir. Status bar şeffaftır; arka plan kenardan kenara devam eder.

Orijinal kare tahta `shortestSide` ile ölçülür. Hücreler kare kalır. İnce board border (`width: 1.4`) geri gelir. Taş ölçeği `cell * 0.9` olarak kalır. Alt tepsi yine yükseklik 152 olan üç `Expanded` yuvadır. Practice dış tepsi kabuğu `background` alpha `0.15` ve `border` alpha `0.20` ile başlar; bulutlar kabuğun arkasından görünür. İç yuva seçim göstergesi ve dokunma alanı durur. Turnuva tepsisi opak `0.92` kabuğunda kalır.

Practice engelli hücre orijinal koyu dolgudur (`GameTokens.cellBlocked`) ve X çizilmez. Turnuva X işareti `paintBlockedMark` varsayılanı ile durur.

Seçili taşın yasal hücresi Practice ve Tournament play’de dört ince köşe işaretidir (`target_overlay.svg` geometrisi: inset 28/256, kol 78). Stroke `4.5/256`. Hale opaklığı 0.14. Renk `GameTokens.accent`. Hücre merkezi boş kalır. Aynı `LegalCornerTargetPainter` kullanılır.

Practice ve Tournament play aynı Level Board Frame paketini kullanır (`assets/game_board_frames/`, 400/800/1200, `CelestialPlayBoard`). Tier, mevcut `ProfileFrameTier` kaydıdır. Profil GET tek uçuştur; gameplay her girişte yeni istek açmaz. Guest, level 1, bilinmeyen ve epoch uyuşmazlığı Neutral’dır. Overlay `boardSide * 1024/976` ve tahta merkezine oturur. Slot dışına taşan mürekkep header, süre ve tepsi sınırında kırpılır. Izgara ölçüsü değişmez. Eski 1.4 px border play ekranlarında görünmez kalır; genişliği durur.

Practice ve Tournament play OfferTray ortak dış kabuğu yoktur: border yok, arka plan yok, gölge yok. Üç slotun kendi çerçevesi durur. Engelli hücre koyu boş yüzeydir; X yoktur.

Metal çerçeve, kristal, PRATİK plakası ve merkez motifi runtime'dan çıkarıldı. `apps/mobile/assets/game_board/` bundle'da yoktur. SVG ve önceki önizlemeler `docs/design/game_board/celestial/practice/` altında arşiv olarak durur; production bunları çizmez. `GameBoard` / `GameBoardSkin` runtime tipleri kaldırıldı. Yeni dekorasyon eklenmez.

## 6. PZD-64 — yeni özel taş ve combo görsel sözleşmesi

### Normal stone identity (source audit)

| Görsel | GameTokens primary | Deep | Domain / mevcut renderer |
| --- | --- | --- | --- |
| Yeşil yuvarlak | #27C99A | #064A3C | circle |
| Mor diamond | #B533E9 | #1A083E | diamond |
| Sarı çokgen | #FFC22A | #6A2E06 | wire triangle → flat-top hexagon |

Owner sarıyı **sekizgen** tarif etti; gerçek main `PiecePainter.shapePath` ve `ProtoShapeGeometry.flatTopHexagon` 6 köşe gösterir. Bu farkı PZD-64 audit/gerçek cihaz screenshot ile owner'a sun; onaysız hexagon→octagon veya wire değişikliği yapma. Legacy triangle wire'ı üçgen çizmek için kullanma. Mevcut PZD-59 footprint, padding, 4 direction arrow, board/tray parity ve hit area korunur.

### Yeni tasarım adayları (owner görsel onayı gerekir)

| Taş / effect | Aynı aileye ait öneri | Korunacak işlev |
| --- | --- | --- |
| Joker | Premium fasetli prizma / çok renkli kontrollü spektral işaret | Wild identity açık; match rengi ile base shape karıştırılmaz |
| Bomba | Kristal çekirdek, metal çember/bevel, belirgin detonasyon sembolü | 3×3 gerçek alanı göster; overlay yön okunu gizlemez |
| Şimşek | İnce metal/kristal şimşek sembolü, yatay/dikey net aks | Engine'in gerçek axis'i; hareket yön okundan ayrı |
| Çarpan | Okunaklı ×2, altın/metal vurgu ve kontrollü facet | Yalnız ilgili wave multiplier, global XP/score iddiası yok |
| Combo | Kısa enerji buildup, gerçek taş renginde burst, halo/shockwave, settle | Gerçek wave count; BRAVO/HARİKA/EFSANE/İnanılmaz copy teknik spec'e göre |

Bu tablo görsel öneridir, yeni gameplay mechanic/onay değildir. Dört taşın scope'u, phase sırası, deterministik tie-break, supply, bonus ve tournament 5/4/3 özel taş hedefi PZD-64 owner/spec kararlarıyla belirlenir. İşaret base identity'den ayrı layer; no overlap, no fake booster, color-only differentiation yok.

### Presentation engine contract

- Immutable engine MoveApplied/WaveResult → deterministic presentation plan → board/tray renderer, score/feedback, SFX, haptic. Practice ve Tournament aynı timeline; server-authoritative result değişmez. Animasyon callback'leri scoring, RNG, bonus grant, terminal state veya ranked outcome üretmez.
- PZD-64 teknik şartnamesindeki wave timing, combo labels, native haptic, audio preloading/polyphony ve independent reduced motion/audio/voice/haptic ayarları korunur. Her gerçek effect bir event'e bağlı; pause/resume, background, cancel, logout, duplicate callback generation fence; no vibration/SFX spam.
- Patlama efektleri görsel formdan türetilir: circle/diamond/polygon parçacık, gerçek renk; sıcak highlight/metallic glint tamamlayıcıdır. Shockwave tahta sınırını ve input/score readability'yi bozmaz. Combo/bonus mesajı tek feedback presenter ile uyumlu; `AppTopBannerHost` / `presentAppFeedback` sözleşmesi değişmez, SnackBar/Toast paralel kanalı yok.
- Bounded particle pool, predictable lifetime, cached geometry, no per-cell bitmap decode/large blur/saveLayer loop. 60 FPS hedefi, gerçek cihaz p95 frame/memory/thermal/audio/haptic kanıtı; ölçmeden PASS deme. Reduced motion'da olay bilgisi ve skor değişmez; yalnız hareket yoğunluğu azalır.

## 7. Zorunlu PZD-64 visual acceptance / regression

**Kod öncesi:** actual main/release ref, bu MD, Artwork V2 manifest, alpha geometry, badge design, PZD-64 v1.1 spec, `AGENTS.md`, ledger, iki runbook, observability gate ve accepted ADR'ler. Normal board gerçek screenshot + asset hash/diff baseline. PZD-64 geliştirme başlamadan önce special stone + combo style sheet: 5×5/6×6/7×7, board+tray, 4 directions, light/dark, reduced motion, real-size screenshots, normal+special, readable score. Owner onayı alınmadan final artwork/palette/normal silhouette değişikliği production'a bağlanmaz.

**Regression minimum:** 
- `apps/mobile/test/progression/level_frame_asset_catalog_test.dart`, `level_frame_alpha_geometry_test.dart`, `level_frame_png_widget_test.dart`, `profile_frame_option_c_geometry_test.dart`, `profile_frame_repaint_isolation_test.dart`, `profile_frame_golden_test.dart`, `level_frame_studio_test.dart`.
- `apps/mobile/test/badges/badge_medallion_golden_test.dart`: 42 earned + locked, capsule/label, no cropped ornaments.
- `apps/mobile/test/tournament/celestial_app_atmosphere_evidence_test.dart`, `profile_celestial_backdrop_test.dart`: non-gameplay 1 backdrop, gameplay exclusion, both themes. Reference screenshots: `player-level-frame-prototypes/pzd-65/celestial-app-atmosphere-evidence/`.
- `apps/mobile/test/presentation/piece_glyph_triangle_arrow_test.dart`, existing PZD-47/PZD-59 tests, new special + timeline parity tests. No blanket golden regeneration or muting; compare exact baseline, explain intended differences and obtain owner acceptance.
- Auth/logout/guest/public records/XP/idempotency, ads/share, no Log Gönder regression; iPhone physical UAT and required pre-production Android/production acceptance under PZD-35 per 2026-12-08 owner decision. Do not mark unexecuted checks PASS; no production launch approval inferred from feature Done.
- Evidence: baseline & final SHA, PR, golden/screenshot paths, asset license/source/hash, dimensions, theme/size matrix, actual frame/latency stats, tests and NOT_RUN. Turkish Geliştirme Özeti + Jira + ledger.

## 8. Non-goals and change control

No changes to PZD-63/PZD-65 approved frame assets, XP economy, public/guest semantics, badge thresholds, cloud asset, compact row geometry, auth, ads, diagnostics or existing board identity just because PZD-64 changes gameplay. Any intentional breaking visual change requires isolated proposal, comparative real-size evidence and explicit owner approval. Do not resurrect rejected prototypes or alter product logic under a design task. PZD-64 must preserve its own server ruleset/manifest/fixture parity and all approved safety gates.

## PZD-79 presentation compatibility (2026-12-27)

New boards have no fixed obstacles in the generator or motor; do not draw fake obstacle cells. The shared V2 matcher and authorized move/row receipts determine clear groups, wave/combo labels and ghost legal destinations. No visual redesign, score geometry, frame asset, effects, accessibility or movement preview policy change in this documentation refresh. Rendering remains subordinate to authoritative state; historical evidence preserves its original geometry.
