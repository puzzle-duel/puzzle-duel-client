# PUZZLE DUEL — GAMEPLAY 2.0

> **PZD-79 — final owner-approved rules, 2026-12-27.** [Current canonical contract](../../docs/features/PZD-79-shared-geometric-resolver.md). All new Practice, Tournament and Wombo sessions use the V2 pattern-first geometric matcher: horizontal/vertical runs ≥3, square, L, T, S/Z, U, plus and monotone staircase (rotations/reflections). Valid subpatterns may clear inside irregular groups; arbitrary connected 4+ never qualifies by size alone. Every cell is playable: zero fixed obstacles in generators and authoritative state, not a visual mask. Match by Shape; unique simultaneous clear, existing directional shift, FIFO row entry and rescan. Preserve existing board sizes, initial stone counts, scoring and moves; Wombo alone has group-size and wave-based move bonuses. Fairness and public replay parity are verified for the integrated source; staging activation, device UAT and diagnostics are separate gates. No new product flag or legacy fallback for new sessions. Historical contracts, data and evidence below are version-specific, not current defaults.

## Deterministik oyun motoru, özel taşlar, combo, animasyon, ses ve haptic tasarım şartnamesi

**Tarih:** 6 Aralık 2026 · **Revizyon:** 1.1 · **Durum:** Geliştirme tasarım adayı / denge değerleri UAT onayına tabi  
**Hedef:** Store öncesi oyun deneyimi; iOS + Android, Practice + Tournament  
**Okuyucu:** Cursor, client/backend geliştiricileri, QA, ürün sahibi  
**İlgili depolar:** `puzzle-duel-client`, `puzzle-duel-backend`  
**Release referansı:** `version/0.0.5` üzerinden kaynak incelemesi; gerçek hedef dalı ve PZD-63 ile ilişkisi ürün sahibi tarafından ayrıca belirlenir. Jira numarası uydurulmaz.

---

## 0. Cursor için bağlayıcı uygulama talimatı

Bu metin yalnızca fikir listesi değildir. Yeni motorun, üreticinin, kullanıcı deneyiminin ve doğrulama kapılarının önerilen sözleşmesidir. Amaç oyuncunun her başarılı hamlede oyunu hissetmesi, 2–3 dalgalı comboların daha erişilebilir olması ve yüksek seviyeli comboların ustalık gerektirmesidir. Turnuva adaleti ve geçmiş verilerin doğruluğu görsel iyileştirmeden daha önceliklidir.

**Herhangi bir kod değişikliğinden önce:**

1. Her iki deponun gerçek hedef ref'ini ve HEAD'ini kaydet; `AGENTS.md`, `.cursor` kuralları, client `docs/DEVELOPMENT-HISTORY.md`, her iki `docs/staging/SERVER-CONFIG.md`, `STAGING-OBSERVABILITY-RELEASE-GATE.md`, engine/contract belgeleri, ilgili ADR, Jira ve önceki PR'ları oku. Yerel değişiklikleri koru; otomatik stash/reset/remote sync yapma.
2. Mevcut Practice/Tournament manifest, ruleset dispatch, replay, skor, terminal, teklif, animasyon, ayar, audio, haptic ve latency akışlarının gerçek dosyalarını ve sözleşmelerini çıkart. Eski davranışların baseline testini al. Özellikle production turnuva manifestlerinin hangi profil ve sürümü kullandığını doğrula; bu belge generator varsayılanlarını gösterir, canlı manifest örneği değildir.
3. Bu şartnamedeki `ADAY` değerleri için simülasyon ve tasarım prototipi hazırla; sonucu yaz. Yeni kural kimliği, skor epoch kararı, combo ölçüm hedefi, içerik lisansı ve release dalı ürün sahibi onayı olmadan production'a sabitlenmez. Çelişki varsa tahmin ederek kodlama; belgeli çözüm önerisi sun.
4. Engine ve generator saf Dart/TypeScript kalsın. Flutter/Flame yalnızca sunumu oynatsın; hiçbir ses, frame, titreşim, animasyon callback'i veya cihaz performansı ranked sonucu belirleyemez.
5. **Log Gönder mutlak no-regression:** guest + verified hesap, HTTP 201 + reportId, Request ID / Report ID Inspector korelasyonu fiziksel staging cihazında doğrulanmadan merge/release/Done yok. Firebase/Crash Test, auth ve privacy-safe tanılar korunur. Yeşil CI tek başına yeterli değildir. Her adımın öncesinde etki analizi, sonrasında kanıt ve ledger kaydı zorunlu.
6. Onaysız merge, deploy, migration, feature flag aktivasyonu, ücretli SDK/asset satın alma, Jira Done yok. Her faz sonunda “Geliştirme Özeti”: ne/neden/nasıl, dosyalar, SHA/PR, test sonuçları ve atlananlar, CI, Jira, riskler, UAT/Inspector kanıtı.

## 1. Doğrulanmış baseline ve tasarım kapsamı

`version/0.0.5` ref'inden okunan kaynaklarda mevcut taş `shape + direction` bilgisinden oluşur. Şekiller circle, diamond, triangle; yönler up, right, down, left. Renk, sunum özelliğidir; eşleşmenin iş kuralı şekildir. Yatay/dikey 3+ aynı şekil birlikte temizlenir; çaprazlar eşleşmez. Her temizleme dalgasından sonra sağ kalan taşlar **kendi ok yönlerine bir hücre** ilerler. Hedefin kayma öncesi boş ve engelsiz olması gerekir; iki taş aynı hedefe talip olursa ikisi de yerinde kalır. Genel yerçekimi veya board refill yoktur. Hareket etmeyen taş `moved` listesine girmez. Clear yoksa shift yoktur.

| Generator varsayılanı | Easy | Medium | Hard |
|---|---:|---:|---:|
| Tahta | 5×5 | 6×6 | 7×7 |
| Hamle limiti | 15 | 12 | 10 |
| Engel | 1 | 2 | 4 |
| Başlangıç dolu hücre | 6 | 10 | 16 |
| Toplam sonlu taş arzı (limit + 2) | 17 | 14 | 12 |
| İlk teklif | 3 | 3 | 3 |
| Gelecek arz | 14 | 11 | 9 |

Kaynakta mevcut generator `gen-001.v1`, oluşturulan ranked challenge `core-001.v2`; ayrıca Dart/TS v3 çözümleyici ve turnuva entegrasyon belgeleri var. Aktif turnuva ruleset dispatch'i ayrıca doğrulanacaktır. Mevcut dalga skoru `100 × uniqueClearedCount × waveIndex`; dalga sayısı aynı hamle içinde sıfırdan başlar, ilk dalga 1'dir. Arz baştan belirlenir; kullanılan tek slot sıradaki taşla yenilenir. Son hamlede yeni taş icat edilmez. v2 null / v3 spent gibi geçmiş temsil farkları aynen korunur.

**Revizyon 1.1 — ürün sahibi 6 Aralık 2026:** Turnuva oynanabilirliği revizyonu genel olarak kabul edildi; özel taş sayısı Easy/Medium/Hard için kesin ürün hedefi olarak 5/4/3 düzeltildi. Yeni motor için aşağıdaki başlangıç profilleri ve bonus hamle mekanizması tasarım girdisidir. Denge, süre, skor ekonomisi ve ayrıntılı teknik parametreler simülasyon/UAT ile doğrulanacaktır. Eski ruleset profilleri değiştirilmez.

| Yeni v4 profil hedefi | Easy | Medium | Hard |
|---|---:|---:|---:|
| Tahta | 5×5 | 6×6 | 7×7 |
| Temel hamle limiti M | 25 | 22 | 20 |
| Başlangıç taşları | 10 | 15 | 22 |
| Engel | 1 | 2 | 4 |
| Planlı özel taş | 5 | 4 | 3 |
| Bonus hamle üst sınırı B | 8 | 6 | 5 |
| Azami hamle T=M+B | 33 | 28 | 25 |
| Baştan üretilen sonlu arz T+2 | 35 | 30 | 27 |

Tahta boyutu, engel sayısı, yön/shift, eşleşme ve üç slot korunur. İkişer Easy/Medium/Hard alt oyun varsayımıyla mevcut günlük seri 74, yeni temel seri 134, azami 172 hamledir; aktif seri yapısını kaynakta doğrula. Gerçek cihazlarda p50/p90 süre, abandon ve erken bitiş ölçülmeden rollout yapma.

### 1.1 Taş kimliği — görsel kaynak sözleşmesi

| Motor/wire | Mevcut sunum | Renk (GameTokens fill) |
|---|---|---|
| `circle` | Yeşil yuvarlak | `#27C99A` |
| `diamond` | Mor diamond | `#B533E9` |
| `triangle` | Sarı çokgen; kaynakta flat-top hexagon | `#FFC22A` |

Owner sarı taşı sekizgen olarak tarif etti; `version/0.0.5` `piece_glyph.dart` kodu açıkça `Shape.triangle => 'hexagon'` ve flat-top hexagon sunumu belirtmektedir. Fiziksel cihaz görünümü ile doğrula; owner onayı olmadan geometriyi değiştirme veya `triangle` wire değerini yeniden adlandırma. Üçgen şekli çizme. Mevcut PiecePainter, premium material palette, ok geometrisi ve PZD-59 footprint korunur. Özel taşlar taban şeklinin rengini ve yönünü korur; özel işaretler ayrı katmandır. Bomba/şimşek/çarpan için rastgele yeni normal taş renkleri üretme. Joker okunabilir, mevcut paletle uyumlu ayrı görsel kimlik taşır. Particle renkleri gerçek temizlenen taşın paletinden türetilir.

**Kapsam:** Joker, Bomba, Şimşek, Çarpan; deterministik özel taş takvimi; Combo Opportunity Engine (başlangıç manifesti kalite seçimi); zincirler; skor ve replay; client/backend parity; premium Game Feel; lokal seslendirme ve SFX; titreşim; erişilebilirlik; denge simülasyonu; offline/restore; sonuç/rekor uyumluluğu.

**Kapsam dışı:** satın alınabilir booster, reklam karşılığı özel taş, kişiye göre ranked zorluk, yeni lig, hesap/UGC yeniden tasarımı, PZD-63 XP formülünü sessizce değiştirme, yeni servis satın alma.

## 2. Ürün prensipleri ve karar sınıfları

- **Kabul edilen kapsam:** dört özel taşın aynı Gameplay 2.0 release'inde olması; 5/4/3 planlı özel taş; artırılmış turnuva hamle/başlangıç taş bütçeleri; combo bonus hamleleri; hamle sayısına bağlı özel taş dağılımı; 2/3/4+ combo anonsları; patlama, SFX ve haptic yenileme; Practice/Tournament eş sunum; sınırsız cascade.
- **Bu belgedeki teknik tasarım adayı:** aşağıdaki özel taş semantiği, takvim, generator seçim yöntemi, combo tanımı, puan politikası, animasyon süreleri ve bütçeleri. Owner bunların ayrıntılarını henüz tek tek onaylamamıştır; Cursor aday değerleri test edilebilir konfigürasyon olarak uygulayabilir, release'i kanıtsız onaylayamaz.
- **Değişmezler:** aynı manifest + aynı kabul edilmiş hamle dizisi = aynı canonical state, score ve terminal; server authoritative; no initial match; invalid move atomik; no arbitrary cascade cap; no duplicate score; mevcut auth/diagnostics/records izolasyonu.

Easy eğlence, Medium strateji, Hard ustalık üzerine kurulmalı. Joker fırsatı kolaylaştırır; Bomba alan açar; Şimşek konumsal karar gerektirir; Çarpan yüksek skoru ödüllendirir. Özel taş bir kazanma garantisi değildir.

## 3. Yeni ruleset veri modeli ve kimlik

Aday kimlikler: `core-001.v4`, `gen-001.v2`, `gameplay2.balance.v1`; kullanımdaki kimliklerle çakışma olmadığını doğrula. Eski v1/v2/v3 parser, serializer, golden bytes, canonical hash ve replay değiştirilmez. Yeni sözleşme kendi fixture ve registry girişine sahiptir. Aşağıdaki alanlar semantik örnektir; wire adları schema review ile tek canonical kontrata sabitlenir.

| kind | shape | direction | axis / factor |
|---|---|---|---|
| normal | mevcut 3 şekilden biri | mevcut 4 yönden biri | yok |
| wild | yok; şekil eşdeğeri çözümleme anında seçilir | mevcut yön | yok |
| bomb | circle/diamond/triangle | mevcut yön | sabit 3×3 etki |
| lightning | circle/diamond/triangle | mevcut yön | horizontal / vertical |
| multiplier | circle/diamond/triangle | mevcut yön | sabit 2 |

Örnek v4 taşları:

```json
{"kind":"normal","shape":"circle","direction":"right"}
{"kind":"wild","direction":"up"}
{"kind":"bomb","shape":"diamond","direction":"left"}
{"kind":"lightning","shape":"triangle","direction":"down","axis":"horizontal"}
{"kind":"multiplier","shape":"circle","direction":"right","factor":2}
```

Gerçek enum wire değerlerini baseline'dan doğrula; yeni tipleri eski payload'lara enjekte etme. Unknown kind/axis/shape, uyuşmayan alan, null, taş üst üste binmesi, out-of-bounds, obstacle üstüne yerleştirme, unsafe integer, sıralama hatası fail-closed. `axis` yön oku ile aynı kavram değildir; UI'da ikisi farklı ikonlarla okunur. Tüm özel taşlar mevcut hareket yönü ve shift çatışma kurallarına tabidir. Her dalgada temizlenen ve taşınan taşların kind dahil immutable descriptor'ları sunum ve parity fixture'ında tutulur. UUID, tarih veya rastgele UI id canonical state'e eklenmez; hareket izlemek için geçici `(turn,wave,sourceIndex)` kullanılabilir.

## 4. Özel taşların kesin davranış adayı

### 4.1 Joker (Wild)

Joker, boş hücreyi tamamlayan ve mevcut 3 şekilden biri olarak eşleşebilen bir taştır; boş hücre veya engelin yerine geçmez. Yerleştirilmesi tek başına patlama değildir. Joker taşının bulunduğu H/V run'ı oluşturmak için geçici tek bir şekil atanır. En az bir gerçek (joker olmayan) aynı şekil taşı içeren 3+ run gerekir; sadece jokerlerden oluşan run eşleşmez. Joker'e atanan şekil kalıcı değildir; clear edilmezse sonraki dalgada yeniden hesaplanabilir.

**Çoklu joker çözümlemesi:** Aynı board snapshot'ında H/V segmentlerini her şekil için tarayarak aday run'ları bul. Jokerlerin ortak kullanıldığı bileşenlerde tutarlı şekil ataması yap. Öncelik: (1) toplam benzersiz match hücresi maksimum; (2) match ile temizlenen gerçek (joker olmayan) taş sayısı maksimum; (3) row-major joker sırasına göre `[circle,diamond,triangle]` lexicographic küçük. Tek joker aynı dalgada iki farklı şekli temsil edemez. Aynı şeklin yatay/dikey kesişiminde bir kez sayılır. Atama yalnızca doğrudan match'e göre yapılır, bomba/multiplier potansiyeline bakarak optimal skor aramaz.

Uygulanabilir deterministik çözüm: aday run'lardan joker bağlantı grafiği, bileşen başına backtracking + branch-and-bound; exhaustive oracle küçük fixture'larda karşılaştırılır. Üretici, bu sürümün her challenge'ında toplam joker arzını en çok 3 ile sınırlandırır (en çok 27 global atama; geçersiz 4+ jokerli yeni manifest reject). Bu üst sınır yalnızca arz doğrulaması içindir, cascade sınırı değildir. Practice uzun oturumunda da aynı v4 manifest başına sınır geçerlidir; farklı profil gerekiyorsa ayrı onay. Runtime zaman aşımında kısmi match/score döndürme.

### 4.2 Bomba (Bomb)

Bomba renk/şekil kimliğini korur ve normal eşleşmeye katılır. Match ile ya da bir başka özel taş etkisiyle temizlenirse bulunduğu hücre merkezli 3×3 Chebyshev alanını etkiler. Tahta dışı yok sayılır. Merkez ve etki alanındaki dolu hücreler benzersiz clear setine alınır; boş hücreler ve engeller puan üretmez, engel silinmez. Engel bombanın alanını bölmez; engel hücresinin öte tarafındaki etki alanı da kapsanır. Merkez, kenar ve köşe sırasıyla en çok 9/6/4 hücre (engeller ve boşlar hariç) etkilenir. Başka bomba veya şimşek aynı closure'da aktive olur. Yerleştirme ile doğrudan patlamaz.

### 4.3 Şimşek (Lightning)

Bir şekil ve hareket yönü taşır; bunlara ek olarak önceden belli yatay/dikey ekseni vardır. Match veya özel taş etkisi ile temizlenince kendi ekseninde satır/sütunu iki yönde temizler. **Engel şimşeğin o yöndeki ışınını durdurur**; engel silinmez. Boş hücre ışını durdurmaz. Etki başka özel taşı aktive edebilir. Eksen üretimde sabitlenir; oyuncu yön seçmez ve motor çalışma anında rastgele karar vermez. Bomba alanı ile şimşek ışını farklı davranışlardır ve eğitimde açık anlatılır.

### 4.4 Çarpan (Multiplier)

Bir şekil ve yön taşır. Match veya başka özel taşla temizlenirse ilgili **tek dalganın** skorunu ×2 yapar. Birden fazla çarpan aynı dalgada aktive edilirse dalga çarpanı yine ×2 (stack yok); farklı dalgalarda ayrı ayrı uygulanabilir. Tüm oyun skoru, XP, eski dalgalar veya sonraki hamleler çarpılmaz. Etki alanı yoktur; kendi hücresinin normal clear puanı vardır. Kendi başına combo üretmez.

### 4.5 Etkileşim matrisi

| Temizleme kaynağı | Joker | Bomba | Şimşek | Çarpan |
|---|---|---|---|---|
| Doğrudan match | Clear | Alan etkisi | Işın | Dalga ×2 |
| Bomba alanı | Clear | Zincir | Zincir | Dalga ×2 |
| Şimşek ışını | Clear | Zincir | Zincir | Dalga ×2 |
| Çarpan | Etki yok | Etki yok | Etki yok | Etki yok |

Her özel taş bir dalgada en fazla bir kez aktive edilir; aynı hücre iki kez skorlanmaz. Zaten clear edilmiş taş ikinci dalgada bulunamaz. Board snapshot değişmeden önce bütün closure çözülür. Joker alan etkisi ile temizlenirse yalnızca clear edilir; yeni bir eşleşme veya yapay bonus üretmez.

## 5. Combo'nun temel matematiği

**Combo = aynı geçerli hamlede tamamlanmış gerçek temizleme dalgalarının sayısı.** Dalga, doğrudan H/V match ile başlar; tüm özel taş closure'ı aynı dalganın parçasıdır. Ardından bir kez shift uygulanır. Shift yeni bir match oluşturursa sonraki dalga başlar. Bir bomba → şimşek → çarpan zinciri görsel olarak ardışık gösterilebilir, fakat yeni match oluşmadan üç ayrı combo sayılamaz. Böylece özel taşlarla combo sayacı yapay şişmez, mevcut wave multiplier anlamı korunur.

Bu, önceki görsel örneklerdeki her özel aktivasyona ayrı combo denmesiyle karışabilecek noktayı kesinleştirir. Öneri: gerçek combo sayacı ve aynı dalga içindeki `chainActivationCount` ayrı sunum metriği; chain event ayrı coşku sağlar ancak skor veya combo sayısı uydurmaz. Ürün sahibi özel aktivasyonların ayrı combo olması yönünde karar verirse yeni scoring contract, XP/rozet etkisi ve simülasyon gerekir; iki tanımı aynı sürümde karıştırma.

| Gerçek dalga | Ekran metni (TR) | EN | Ses / titreşim |
|---:|---|---|---|
| 0 | — | — | yalnızca placement |
| 1 | +skor | +score | kristal pop + light/medium |
| 2 | BRAVO! · 2× COMBO | BRAVO! | iki notalı yükseliş + kısa vurgu |
| 3 | HARİKA! · 3× COMBO | AMAZING! | üç notalı tema + belirgin vurgu |
| 4 | EFSANE! · 4× COMBO | LEGENDARY! | zirve tema + güçlü vuruş |
| 5 | İNANILMAZ! · 5× COMBO | INCREDIBLE! | premium kısa fanfare |
| 6+ | DURDURULAMAZ! · N× COMBO | UNSTOPPABLE! | capped ses/haptic, N gerçek sayı |

Sonraki hamlede sayaç yeniden 0. Aynı dalgada iki ayrı triple veya T/L kesişimi tek wave; toplam benzersiz hücre sayısı ile skor. `chainActivationCount` yalnızca aktive edilmiş bomb/şimşek/çarpan adedini raporlar; Joker match çözümünde ayrı işaretlenebilir. Turnuva XP ve badge kaynağı client UI event'i değil server tarafından doğrulanmış sonuçtur.

**Aday skor:** `waveScore = 100 × uniqueClearedCount × waveIndex × (hasMultiplier ? 2 : 1)`; hamle skoru dalga skorları toplamı. Tüm aritmetik cross-runtime checked nonnegative integer. Yeni puan türü (bomba bonusu, özel taş kullanma bonusu, chain puanı) eklenmez. UI sunumunun gösterdiği puan engine sonucu ile aynıdır.

Örnek: wave1 match üç taş, bomba closure'ı ile toplam 7 farklı hücre → 700; wave2 shift sonrası 3 hücre → 600, BRAVO; wave3 shift sonrası 4 hücre ve bir çarpan → 2400, HARİKA. Hamle toplamı 3700. Birden fazla çarpan aynı wave'de yine 2400. Bu bir algoritma örneğidir, belirli bir seed fixture'ı değildir.

## 6. Deterministik resolve algoritması (Dart ↔ TypeScript)

```text
resolveV4(state, move):
  validate wire + rulesVersion + state invariants
  preserve existing rejection/ended precedence from version contract
  validate move (live slot, legal empty nonblocked coordinate, remaining budget)
  reject unresolved pre-move match (wild-aware)
  candidate = immutable copy, place selected piece once
  initialOccupied = occupied(candidate.board)
  waves = []; waveIndex = 0
  loop:
    snapshot = candidate.board
    matches = findV4Matches(snapshot)          # H/V; joker assignment; sorted
    if matches.empty: break
    waveIndex += 1
    clear = orderedSet(matches)
    activated = emptySet
    pending = priorityQueue(rowMajor, all special cells in clear except wild)
    while pending.notEmpty:
      cell = pending.popMin()
      if cell in activated: continue
      activated.add(cell)
      affected = effects(snapshot[cell], snapshot, blocked)
      for target in affected sorted rowMajor:
        if snapshot[target] occupied and not blocked and clear.add(target):
          if target has activation effect: pending.add(target)
    cleared = clear.sortedRowMajor()
    hasMultiplier = any multiplier in activated
    require len(cleared) >= 3 and clear subset of occupied snapshot
    afterClear = removeAll(snapshot, cleared)
    require occupied(afterClear) == occupied(snapshot) - len(cleared)
    shift = existing one-cell simultaneous direction shift (v4 descriptors)
    require occupied(shift.board) == occupied(afterClear)
    delta = checkedMul(100, len(cleared), waveIndex, hasMultiplier?2:1)
    append WaveResult(waveIndex, cleared, activation order/targets,
                      actualMoved, scoreDelta, phase snapshots or equivalent)
    candidate.board = shift.board
    require waveIndex <= floor(initialOccupied / 3)  # invariant, NOT design cap
  calculate bonus once from final wave count; clamp to remaining bonus cap
  effectiveLimit = baseMoveLimit + cumulativeBonusGranted
  if turnsUsed >= effectiveLimit:
    mark consumed slot spent; retain unused finite reserve without exposing it
  else:
    consume next finite supply item into only the consumed slot
  evaluate terminal AFTER all cascades, bonus calculation and offer commit
  validate final state and checked total score
  return immutable MoveApplied or original state on any failure
```

Priority queue activation order is reproducible, not a timing dependency. Effect geometry uses pre-clear snapshot; result union is independent of order. `activated` finite; no refill occurs during resolution. Since each wave removes >=3, the proof-derived upper bound remains valid. Never stop at 4/5/6 just because animation or UI label is capped. Failures produce original state, no move count, no offer consumption, no effects, no score. Keep `game_ended`, illegal tap, malformed coordinate precedence version-specific. A clear that frees the last empty cell may avoid early board-full; move limit still ends after cascade. On terminal or rejected action do not fabricate a special stone.

## 7. Özel taş arzı — gerçek turnuva hamle bütçesi

**Owner hedefi:** Easy 5, Medium 4, Hard 3 planlı özel taş. Oyun başına sabit takvim; özel taş kullanımı garanti değil. İlk 3 slot normal. Arz oyun öncesinde üretilir; special normal arz elemanının yerine geçer. Bonus için rezerv de baştan üretilir, oyun sırasında yeni RNG/taş icat edilmez. `T = M+B`, `supplyLength = T+2`, `futurePieces.length = T-1` başlangıçta.

| Profil | Temel M | Azami T | Special bütçe | Temel hamle başına sunum | Aday sunum pencereleri (k. hamle sonrasında) |
|---|---:|---:|---:|---:|---|
| Easy | 25 | 33 | 5 | %20 | 2–4, 6–8, 10–12, 14–16, 18–20 |
| Medium | 22 | 28 | 4 | %18,18 | 3–5, 7–9, 11–13, 15–17 |
| Hard | 20 | 25 | 3 | %15 | 4–6, 9–11, 14–16 |

Arz içindeki özel taş oranları sırasıyla 5/35 (%14,29), 4/30 (%13,33), 3/27 (%11,11). Bunlar azami rezerv dahil oranlardır. Her pencere seed ile bir k seçer; en az iki accepted move aralık garanti edilir. Early board-full nedeniyle oyuncu tüm takvimi göremeyebilir. Bonus rezervi normal taştır; bonus kazanan oyuncuya ekstra özel taş hakkı eklenmez. Pencereler adaydır ve simülasyonla doğrulanır.

**Off-by-one:** accepted move k (1..T−1) sonrasında oyun bütçesi devam ediyorsa `futurePieces` başı tüketilir; birleşik initial supply indeksi k+2. İlk üç indeks normal. Yeni taş ancak sonraki hamlede kullanılabilir. Örnek Easy k=3,7,11,15,19 → indeks 5,9,13,17,21. Bütçe terminalinde yeni teklif yok; bonus kazanılmadığı için kullanılmamış rezerv canonical state içinde dokunulmadan saklanır, UI'da gösterilmez. Yeni v4 parser/terminal invariant'ı buna izin vermeli, legacy v2/v3 spent/null ve empty-stream koşulları değiştirilmez. Erken board-full ama bütçe devam ediyorsa mevcut consumed-slot replacement sırası korunur; ardından no_legal_moves terminali. Bu v4 sözleşme adayı fixture ile doğrulanır.

### 7.0 Bonus hamle — combo ödülü

| Hamle sonunda gerçek wave sayısı | Ödül |
|---|---:|
| 0–2 | 0 |
| 3 | +1 |
| 4 | +2 |
| 5+ | +3 |

Ödül yalnızca tamamlanmış hamlenin en yüksek wave sayısına göre tek sefer verilir; 5 dalgada 1+2+3 birikmez. `grant = min(requested, B - cumulativeBonusGranted)`. `turnsUsed` yalnız accepted move ile +1. `remainingMoves = M + cumulativeBonusGranted - turnsUsed`. Bonus son temel hamlede de kazanılabilir; önce cascade tamamen çözülür, sonra grant, sonra consumed-slot commit, sonra terminal. Bonus dolu tahtayı açmaz ve legal hamle yoksa oyun biter. Bonus score multiplier değildir; duplicate/retry/restore/replay ile ikinci kez kazanılmaz. Yeni state/hash/checkpoint/manifest alanları baseMoveLimit, bonusCap, bonusGranted (ve türetilmiş effectiveLimit) için strict parser, checked integer, authoritative replay gerektirir. M+B aşılmaz; bonus sona erince reserve tüketimi durur. UI yalnız engine'in gerçek grant değerini `+N HAMLE` olarak animasyon/ses/haptic ile gösterir; cap doluysa kazanım anonsu yok. Combo enerji barı ayrı aday deneydir: bu revizyonda ikinci bir özel taş ödül kaynağı olarak aktive edilmez; sabit 5/4/3 hedefini veya finite supply'ı ihlal etmemeli. Enerji mekanizmasının nihai kapsamı simülasyon ve ayrı ürün kararı ister.

### 7.1 Tür seçimi

Önceki aday yüzdeler, kısa oyun başına küsurat üretir; bu nedenle slot sıklığı ve tür frekansı ayrı tanımlanır. Aday weights, integer yüzde:

| Profil | Joker | Bomba | Şimşek | Çarpan |
|---|---:|---:|---:|---:|
| Easy | 35 | 30 | 25 | 10 |
| Medium | 30 | 30 | 25 | 15 |
| Hard | 25 | 30 | 25 | 20 |

**Tür seçim adayı:** Easy 5 özel taş: dört türün her birinden bir adet + weighted ekstra bir taş; Medium 4: her türden bir adet; Hard 3: üç farklı tür weighted without replacement. Takvime deterministik shuffle. Hard'da dört tür de farklı seed'lerde erişilebilir. Easy'de maksimum iki aynı tür; Medium/Hard'da maksimum bir aynı tür. Ağırlıklar koşullu seçim parametresidir, gerçek oranlar değildir; özellikle Medium eşit coverage nedeniyle weights bu aday seçimde kullanılmaz. Nihai coverage/frekans politikası simülasyon ve review ile sabitlenir. Başlangıçta cross-game mutable sayaç yoktur. Ücret/reklam/oyuncu kimliğine bağlı üretim yok.

### 7.2 Saklama ve adalet

Oyuncu Joker'i tray'de bekletebilir, diğer slotu tüketebilir. Takvim tüketilen hamleye göre çalışır, elde saklanan özel taş nedeniyle sonraki planlanan özel taş iptal edilmez. Tray'deki üç slot limitini aşma, taş overwrite etme, özel taş TTL, pity reroll veya dördüncü slot yok. Slot seçimine bağlı olarak fiziksel konum değişebilir, fakat aynı accepted move index'inde aynı precomputed special descriptor sunulur. Rejected tap, background, retry, reklam, reconnect, account change yeni taş üretmez. Kaynak bittiğinde invent etme. Resume, canonical state + manifest + kabul edilmiş move ledger ile tam geri yüklenir.

### 7.3 Seed ve generator contract

Yeni generator v2 için eski PCG32 known-answer vectors ve unbiased `randBound` kullanılmalı. Normal board/normal supply, special takvim, türler ve special descriptor yön/shape/axis draw sırası yazılı hale getirilir. Aday yöntem: base seed'den SHA-256 domain separation ile alt-seed'ler (`PZD|gen-001.v2|board|seed`, `...|schedule|seed`, `...|type|seed`, `...|descriptor|seed`, ASCII, seed canonical unsigned decimal; digest'in ilk 4 byte'ı big-endian uint32). PCG32 her alt-seed için mevcut init/wrap algoritmasıyla başlatılır. Bu yalnızca v2 için; v1 tek stream değişmez. Modulo bias, host RNG, floating probability, hash-map iteration order, cihaz saati yasak. Rejection sayısı, aday sıra, shuffle ve tüm random draw order iki dilde fixture ile doğrulanır. Denge config'i immutable hash'e bağlanır; Remote Config canlı ranked oyunu değiştiremez.

## 8. Combo Opportunity Engine — fırsat üret, sonucu değil

Turnuva adaleti için oyun esnasında oyuncunun tahtasına göre yeni taş uydurmak mevcut sonlu arz kuralını ihlal eder. Yeni tasarım bu nedenle **offline/pre-start manifest kalite seçimi** yapar. Oyuncunun skoru, geçmişi, kimliği, harcaması ve başarısına bakmaz. Practice için de ilk release'te aynı motor ve üretim politikası; kişiselleştirilmiş kolaylaştırma yok.

Aday algoritma:

1. Aynı seed/profile/balance config'ten deterministik sırada en çok 16 aday manifest üret. Her aday için board + finite supply; ilk board'da wild dahil hiçbir hazır match yok, S0/S1 validation zorunlu. Aday seed'i `SHA256("PZD|gen-001.v2|candidate|" + seed + "|" + ordinal)` ilk 4 byte big-endian; ordinal 0..15. Mevcut 256 board attempt limiti korunur (toplam work cap ölçülecek).
2. Her aday üzerinde aynı pure v4 engine ile sınırlı beam search: ilk 5 kabul edilmiş hamle derinliği (budget kadar), beam width 12, her state'te tüm legal `(offerIndex, row, col)` row-major taranır. Canonical state hash ile dedupe; stable tie-break. Node expansion için aday başına sabit 10.000 legal simulation budget; duvar saati karar vermez. Search bütçesi dolarsa kalan adayların değerlendirme biçimi deterministik; eksik probe sonucu tam doğrulanmış gibi etiketlenmez.
3. Tüm profillerde ilk tekliften en az bir skorlu legal hamle zorunlu kalite hedefi; Easy için ilk hamlede 2+ gerçek wave fırsatı aranır ve ilk 5 hamlede 2+ gerçek wave fırsatı ölçülür; legal option sayısı, dead-end oranı, başlangıç potansiyeli, skor ve special exploit riski ölçülür. Greedy yol ve beam yolu ayrı sinyal. İlk hamlede mutlak 3+ combo garantisi yok. Hard hedefi daha zor, fakat erişilebilir olmalı.
4. Aday sıralama sözleşmesi: önce zorunlu S0/S1; sonra tam probe; İlk hamlede skor üreten seçenek zorunlu; Easy: ilk hamlede 2+ yol var > ilk 5 içinde 2+ yol var > daha erken ilk 2+ > daha çok farklı 2+ ilk-hamle kökü; Medium/Hard kalite threshold'ları simülasyonla ayarlanır. Son tie-break ordinal küçük. Bütün skorlar integer tuple; aday seçimi bir kez canonical manifest üretiminde yapılır. Probe hesaplama maliyeti ölçülür. Geçerli ama düşük kaliteli fallback ile S0/S1-invalid manifest birbirinden ayrılır; fallback policy owner review. Hiç geçerli aday yoksa typed generation failure.
5. Yeni turnuva manifesti oluşturulduktan sonra immutable. Backend publish öncesi generator + parity; client online manifest'i yeniden optimize etmez. Offline Practice aynı seed/config için deterministik; üretim UI thread'i bloke etmez. Eski manifestte v1 generator olduğu gibi çalışır.

**Önemli:** Search sadece fırsatın mümkün olduğunu gösterir; ortalama oyuncunun bunu seçeceğini kanıtlamaz. İlk 5 hamle kısa probe'udur; tam oyun denge simülasyonları ayrıca yürütülür. Parametreleri production'a alırken CPU/latency ölçümü ve owner kabulü gerekir.

## 9. Denge deneyleri ve sayısal kabul hedefleri

Mevcut motor ile v4'ü aynı seed listesi/profile ve eşdeğer bot politikaları üzerinde karşılaştır. En az 10.000 seed/profile/engine baseline ve aday; hızlı CI smoke 100 seed/profile, nightly/offline tam corpus. Rastgele legal bot (deterministik), immediate-match greedy, 1–2 lookahead (casual proxy), güçlü beam bot (expert proxy). Aynı bot stratejisi ve stable tie-break; sürüm farkı olan board'larda paired seed'in yalnızca deney eşleştirmesi olduğunu yaz. Bot insan değildir; insan UAT ayrıca gerekir.

| Skorlu hamleler içinde hedef (ADAY, casual proxy) | Easy | Medium | Hard |
|---|---:|---:|---:|
| Tek wave | %40 | %50 | %60 |
| 2 wave | %35 | %32 | %28 |
| 3 wave | %17 | %13 | %9 |
| 4 wave | %6 | %4 | %2 |
| 5+ wave | %2 | %1 | %1 |
| 2+ toplam | %60 | %50 | %40 |

Bu oranlar ölçülmüş gerçek değildir ve board doluluk/geometri nedeniyle yeni 25/22/20 temel hamle bütçesinde erişilemeyebilir. Özellikle 4–5 wave hedeflerinin minimum occupied count gerektirdiği unutulmasın. Ulaşılmıyorsa hayali wave üretme, ücretsiz puan ekleme veya move limitini gizlice artırma; gözlenen sonuçları ve trade-off'u raporla. Öncelik 2–3 gerçek cascade erişilebilirliği. Acceptance: owner'ın onayladığı yeni hedefler gerçekleşsin; aksi durumda tuning/review.

Zorunlu rapor: bonus kazanım dağılımı, bonus cap hit, unused reserve, full series p50/p90 süre ve early-end/abandon; bütün accepted hamleler içindeki score-producing ratio, combo ratio (hem tüm hamleler hem skorlu hamleler paydası), ilk skorlu/2+ hamle indeksi, oyun başına max combo, sıfır combo oyun oranı, özel taş sunum/kullanım/boşa kalan, early board-full, bitirme oranı, p50/p90/p99 score, p99/max taş clear/chain, skor artış oranı (eskiye göre), casual/expert farkı, her profil CPU p50/p95/p99, manifest generation p95. Sample size, seed corpus hash, bot commit, config hash, CI artefact ve histogramlar kaydedilir. Örnek aday hedef: Easy casual oyuncu skorlu hamlelerde 2+ oranını baseline'a göre anlamlı artırmalı; Easy > Medium > Hard sıralaması gözlenmeli; expert avantajı yok olmamalı. Mutlak score inflation bütçesi owner tarafından baseline ölçümünden sonra onaylanır.

İnsan testi: en az 5 farklı oyuncu, her zorlukta birkaç oyun; 2/3/4 combo anlaşılabilirliği, özel taş ikonlarını açıklamasız tanıma, kontrol hissi, bekleme/ses/haptic yorgunluğu, tekrar oyun isteği. Küçük örneklem istatistiksel kesinlik olarak sunulmaz.

## 10. Animasyon mimarisi — premium ve akıcı Game Feel

Motor sonuçları `GamePresentationEvent` benzeri client-only, immutable event timeline'a dönüştürülür. Mevcut event/animation coordinator varsa genişlet; paralel ikinci motor oluşturma. Önerilen event dizisi:

```text
placementAccepted → waveStart → matchAnticipation
→ specialActivation(s) → clearImpact → particles / scorePulse
→ survivorShift → nextWaveStart ... → finalStatePresented
```

Visual adapter `MoveApplied` ve wave descriptor'larını kullanır. UI yeniden match/score hesaplamaz. Special closure içindeki efekt sırası görsel yönetilebilir fakat canonical sonuç aynı snapshot'a aittir. No scoring waits for rendering. Practice/Tournament aynı component, palette, easing ve wave timing'i kullanır; network reconciliation farklı olabilir. PZD-50 420 ms parity baseline korunur; değişiklik yalnızca owner kabulüyle birlikte iki modda.

### 10.1 Tek dalga önerilen timeline (420 ms temel bütçe)

| Zaman | Olay | Tasarım |
|---|---|---|
| 0–55 ms | Anticipation | Match taşlarında %6–8 scale squeeze, hafif iç aydınlık |
| 55–100 ms | Charge | kısa highlight ve elastik scale, çizgi/alan önizleme |
| 100 ms | Impact | clear, SFX, haptic aynı event anchor |
| 100–230 ms | Explosion | 4–8 premium geometrik fragment/taş, 1 halka; debris fade |
| 160–360 ms | Shift | yalnızca `moved` taşlar kendi gerçek from/to koordinatına; easing out |
| 360–420 ms | Settle | küçük overshoot/fade; bir sonraki dalga hazır |

Particle ve score trail gerektiğinde tail olarak arkada sönümlenir; yeni hamle input hit-test'ini ve completion'ı tutmaz. Taş hareketi 1 hücre, yeni genel gravity yok. Wave içinde special chain activation vurguları 25–45 ms stagger ile aynı pencereye sığdırılır; çok uzun zincirde toplu highlight, hiçbir taşın canonical temizleme listesi atlanmaz. 4+ wave'de aday hızlandırma 350/300 ms; bu değerler ölçüm ve owner parity kabulüne bağlı. Son dalga ardından gereksiz 1–2 sn bekleme yok. Görsel sıra hızlanabilir ama motor sonucu atlanamaz.

### 10.2 Görsel dil

Mevcut geometrik taşların silüeti, normal taş renk paleti ve PZD-59 uniform footprint korunur. Joker: yıldız/kristal, gökkuşağı yerine kontrollü mevcut palet; Bomba: taban şekline bağlı çekirdek/bomb işareti; Şimşek: eksen okunur, yatay/dikey ışın; Çarpan: ×2 okunur. Her taşın şekil ve hareket oku hâlâ görünür; renk tek bilgi taşıyıcısı değildir. Legal move indicator inner padding 5, strokeWidth 1, merkez noktasız kararını bozma. Tema Light/Dark'ta kontrast test edilir. Engel/patlama/preview ayrımı açık.

| Efekt | Tasarım adayı |
|---|---|
| Normal | Taş formundan kopan 4–8 fragment; taş renginde ring; kısa premium pop |
| Joker | Prism sparkle + eşleştiği şekle uygun highlight; sonrasında clear |
| Bomba | Merkezden dairesel shockwave + 3×3 etkilenen hücre highlight; haptic accent |
| Şimşek | Engel/kenara kadar tek eksen çizgisi, hızlı akış; fazla beyaz flash yok |
| Çarpan | ×2 glyph ve wave score pulse; board dışına taşmayan sparkle |
| 2–3 combo | Üst board overlay'de BRAVO/HARİKA, ölçek 0.86→1.05→1; kısa trail |
| 4+ combo | EFSANE / İNANILMAZ; kontrollü local camera shake (2–4 logical px, 80–120 ms), yoğunluk cap |

Combo anonsu overlay'dir; global Top Banner/Snackbar değildir. Board layout yüksekliğini değiştirme; skor alanını zıplatma; reklam banner'ı/offer slotları kaymasın. Overlay `IgnorePointer` ve clip/bounds ile hit-test engellemez; accessibility semantics combo seviyesini söyler, çoklu anonsu birleştirir. Combo yazısı ~550–750 ms (fade dahil), daha yüksek wave mevcut yazıyı aynı bölgede günceller; üst üste stack yok. Score label gerçek authoritative toplamdan animasyonla artar, finalize anında exact. İlk wave'de combo text yok; yeni rekor efekti doğrulanmış sonuçtan gelir.

### 10.3 Lifecycle / input ve performans

Geçerli move submission single-flight; duplicate tap ve aynı frame callback ikinci kabul yaratmaz. Sunum oynarken yeni input mevcut parity politikasıyla güvenli biçimde kilitlenir; animasyon tamamlanınca veya skip/reduced motion ile deterministic final board render edilir. Network request ve server kabulü animasyon callback'ine bağlı değildir. Tournament pending/retry/recovery sırasında ghost score ve tekrar efekt yok; stable moveId/turnIndex ile dedupe. Route dispose, pause, logout, mode switch, account epoch değişimi event queue'yu iptal eder. Restore authoritative snapshot'tan başlar; eski animasyon/ses/titreşimleri tekrar oynatmaz. Ad overlay / çağrı / audio focus kaybında pause/cancel.

Aday bütçeler: 60 fps hedef (16.67 ms frame), 120 Hz cihazda 8.33 ms mümkünse; düşük donanımda degraded visual quality. Release/profile mode fiziksel cihazda p95 frame time ≤16.7 ms (60Hz), p99 ≤33.3 ms, jank oranı < %1 hedef. En çok 120 aktif particle (low tier 48), per tile 4–8; object pool; her frame yeni widget/list/paint asset tahsisi yok; GPU overdraw ölç. 10 ardışık oyun sonra heap kalıcı büyüme ve audio player leak kontrolü. Frame budget aşımında önce particle/shadow/shake azaltılır, board state, skor, match highlight veya input güvenliği azaltılmaz. Engine ve network latency baseline PZD move-latency trace ile ayrı ölçülür; yeni UI staging gecikmesini artırmamalı.

## 11. Audio Engine — tek ses kimliği

Amaç tok, temiz, kısa, premium elektronik/kristal karakter. Mevcut seslerin üstüne rastgele paket eklemek yerine tek audio event bus ve asset manifest. Kısa SFX önceden decode/preload; ilk hamlede disk/network beklemesi yok; platform native düşük latency gerekiyorsa mevcut Flutter audio dependency ile karşılaştır, gereksiz ikinci plugin ekleme. Asset'ler offline bundled, ticari kullanım lisansı kanıtlı veya özgün üretim; geçici placeholder ile final release yok.

| Event | Aday ses tasarımı | Süre / davranış |
|---|---|---|
| select | yumuşak tactile click | 20–45 ms, drag sırasında tekrar yok |
| placement | tok ahşap/kristal tık | 45–90 ms |
| reject | düşük yoğunluklu soft tick | 50–90 ms, debounce |
| clear | kristal pop + az bas | 90–150 ms, taş başına ayrı ses değil wave başına |
| wild | parlak prism shimmer | 100–180 ms |
| bomb | yuvarlak bas + kısa crack | 120–220 ms |
| lightning | elektriksel sweep | 100–180 ms |
| multiplier | kısa double chime | 80–160 ms |
| combo | aynı müzikal motiften yükselen vurgu | 120–300 ms, seviye yükselince pitch/motif değişir |
| verified record | kısa zafer teması | 0.6–1.0 sn, yalnızca bir kez |

Aday özgün motif: pentatonik C5–D5–E5–G5–A5; 2/3/4 wave motif ilerler; 6+ pitch cap. Bu müzik örneği üretim asset'i değildir. Ses şiddeti tek patlamada bile rahatsız edici olmasın. Mix: master limiter, clipping yok, clear/bomb/şimşek aynı wave'de gereksiz loudness toplamaz; max 4–6 concurrent voice, öncelik impact > combo > special texture > UI. Öncelik tablosu ve stale voice cancellation test edilir. Cihaz ses düzeyine saygı, iOS silent switch ve Android audio focus mevcut app politikası ile doğrulanır; arka planda ses yok, reklam audio focus kaybında durdur. Headphone ve Bluetooth gecikmesi core correctness konusu değildir, ölçülecek UAT kalitesi konusu.

**Combo voice:** Türkçe ve İngilizce seslendirme; BRAVO, HARİKA, EFSANE, İNANILMAZ, DURDURULAMAZ metinleri tüm mevcut lokalizasyonlarda çevrilir. İnsan sesi kısa ve kendinden emin; bağırma yok. Yeni daha yüksek combo gelince önceki konuşmayı kuyrukta biriktirme; stale anonsu kes veya coalesce; final en yüksek seviye okunabilir. Aday minimum spacing 350 ms; hızlı zincirde visual her seviye, voice en yüksek geçerli seviye. TTS fallback kullanılırsa dil/latency/silent davranışı ayrı UAT ve onay ister; network TTS zorunlu değil. Ses seviyesi ayarı ve voice toggle bağımsız, master mute tüm sesleri durdurur. Ayarlar persist edilir; mevcut kullanıcı tercihleri kaybolmaz.

## 12. Haptic Engine — fiziksel tatmin

iOS: Core Haptics capability + engine lifecycle; destek yoksa UIFeedbackGenerator uygun fallback. Android: VibrationEffect/capability + amplitude kontrolü destekleniyorsa pattern; destek yoksa basit kısa feedback. Android minimum SDK ve permission mevcut manifestten doğrulanır. Simülatör haptic PASS kanıtı sayılmaz. Haptic çalışmazsa gameplay, score, network veya animation akışı asla fail etmez. Sistem/uygulama accessibility ayarlarına uy; normal düşük titreşim, bağımsız Haptic toggle.

| Event | Aday pattern | Not |
|---|---|---|
| select | 10–15 ms hafif tick | Yalnız seçim, drag'da değil |
| placement | 15–25 ms hafif | clear aynı anchor'a yakınsa birleştir |
| reject | 15–25 ms kısa uyarı | tekrar spam yok |
| normal clear | 20–35 ms medium | wave impact anı |
| 2× | iki kısa pulse, 35–50 ms aralık | BRAVO accent |
| 3× | iki/üç yükselen pulse, toplam ≤140 ms | HARİKA |
| 4× | 1 güçlü + kısa tail, toplam ≤150 ms | EFSANE |
| 5+ | capped premium pattern ≤180 ms | yoğunluk sonsuz yükselmez |
| bomb / lightning | tek special accent | wave pulse ile coalesce |
| record | kısa başarı pattern | doğrulanmış sonuç başına bir kez |

Süreler cross-platform gerçek hissin birebir eşitliğini garanti etmez. Native waveform parametreleri ölçümle ayarlanır; haptic `intensity/sharpness` 0..1 (iOS) ve desteklenen amplitude (Android) kullanımı cihaz kabiliyetine göre. Tek dalgada taş başına titreşim yok. Aday global refractory 60 ms, aynı anda en fazla bir pattern; en yüksek öncelik wins, stale pattern cancel. 6+ comboda cap; uzun sürekli titreşim yok. Background/route exit/ad/logout/reduced haptic ayarında cancel. Haptic tetikleme event-id ile bir kez; rebuild/restore/retry ikinci kez oynatmaz. Ses ve titreşim impact anchor'ı hedefi ±30 ms, cihazda kamera/audio ölçümü ile doğrulanır.

## 13. Erişilebilirlik, ayarlar, onboarding

Ayarlar: master Ses, Combo Seslendirmesi, Titreşim, Azaltılmış Animasyon (sistem reduce motion öncelikli). Opsiyonel ses seviyesi mevcut UI pattern ile. Reduced motion: shake yok, minimal particle, 80–150 ms fade/shift alternatifleri, score/semantics aynı; otomatik flash/strobe yok. Renk körlüğü için şekil + ikon + yön; special preview'da etki alanı ve eksen; TalkBack/VoiceOver erişilebilir isim ve “Joker, yukarı yönlü”, “Şimşek, yatay eksen, aşağı yönlü” gibi açıklama. İlk özel taş kullanımında küçük, dismissible contextual coach mark; ranked timer/entitlement etkilemez, hamle zorlamaz. Eğitim Practice'te de gösterilebilir. Localized string key'ler, uzun diller, RTL mevcut destek durumuna göre test edilir. Ad banner ve sonuç ekranı layout'u stabil kalır.

## 14. Backend, canonical contract, güvenlik ve veri maliyeti

Yeni ruleset engine server'da authoritative replay olarak eklenir; client score/stateHash/terminalReason güvenilir ranked veri değildir. Manifest rulesVersion/generatorVersion/balanceConfigHash, başlangıç board/supply ve seed sözleşmesine bağlanır. Her turnuva move ledger existing idempotency, writer generation, session recovery, ingress cutoff, entitlement ve ordering ile doğrulanır. Engine saf; DB, auth, clock, HTTP bağımlılığı yok. Manifest şeması, registry ve serialization geriye uyumlu yapılır. Yeni client eski manifestleri okuyabilir; eski client v4 manifest ile yanlış oyun açamaz. Capability handshake veya mevcut min-client gate; unsupported version açık localized hata; v4 turnuva hakkı tüketilmeden önce capability doğrulanmalı. Başlamış turnuva sürümü değişmez. Yeni manifest yayınını flag ile durdurmak mevcut v4 replay desteğini kapatmak anlamına gelmez.

**DB maliyeti:** her wave/particle/haptic için satır yok; mevcut ledger/checkpoint/manifest yapılarını reuse. Ek alan gerekiyorsa additive migration + index/EXPLAIN + backup/restore/plan; gerçek schema audit olmadan migration gereklidir deneme. Per-move wave transcript'i mevcut replay'den türetilebilir, full presentation payload'u DB'ye yazma. Baseline ve v4 JSON boyutlarını byte/p50/p95 ölç; read/write amplification, server CPU ve PostgreSQL storage tahmini (10k/100k/1M oyun) raporla. New service, paid storage, secret/config değişikliği default yok.

**Skor ekonomisi release blocker:** eski rekorlar yeni daha yüksek skorlarla ezilmemeli; eski sonuçların canonical replay ve görünürlüğü korunur. Aday `scoreEpoch` (ör. legacy vs gameplay2) ile yeni ve eski PB/ranking/record ayrımı, mevcut veri modelinde rulesVersion alanı varsa onu kullan. Aynı leaderboard penceresinde farklı epoch skorlarını ham toplama. Weekly cutover: yeni manifestleri UTC haftalık sınırda etkinleştir; başlamış seri eski sürümle biter, günlük/haftalık 4 kategori publish ve altı verified completion sözleşmesi korunur. Geçmiş sezon verileri silinmez veya yeniden skorlanmaz. Profilde gerekirse geçmiş rekor etiketi; public records yalnız verified Tournament. Practice offline kayıt/sync account fencing; version kaydı yoksa güvenli legacy sınıflama, sahibi onaylamadan yanlış migration/backfill yok. PZD-63 XP/level/rozet etkisi ayrı analiz: skor bazlı XP varsa enflasyon ölç, XP/level retroaktif değiştirme; server idempotency. Yeni motor bu kararlar verilmeden ranked rollout'a açılmaz.

## 15. Observability / Log Gönder

Mevcut latency contract ve privacy-safe logging uzatılır: rulesVersion, generatorVersion, balanceVersion, profile, acceptedTurnIndex, waveCount, specialPresentedKind, activationCounts, timings (resolve, replay, render, firstImpact), safe failure code. Board/seed/move ledger ham dump'ı, auth token/session secret, PII, raw provider bilgisi loglanmaz; mevcut redaction allowlist. Diagnostic failure score veya gameplay'i engellemez; mevcut Log Gönder retry/auth davranışını değiştirme. Normal analytics'te per-particle event yok, per-game aggregate/sampling; verified leaderboard için analytics doğruluk kaynağı değil. Fiziksel staging'de guest + Google doğrulanmış hesap, log upload HTTP 201, reportId ekranda, Request ID / Report ID Inspector matching, Crash Test ve dSYM/Android symbol akışı mevcut prosedür. UAT kanıtları private/sanitized saklanır. Test `NOT_RUN` ise `PASS` yazılmaz.

## 16. Kabul testleri — minimum zorunlu matrisi

| ID | Test | Beklenen |
|---|---|---|
| ENG-01 | Eski tüm v1/v2/v3 fixtures, generator vectors ve hashes | Birebir aynı; regression yok |
| ENG-02 | Normal no-match, illegal, ended, pre-match invalid | No score/shift on no match; invalid atomik, mevcut precedence |
| ENG-03 | H/V match + overlap, diagonals, yön farklı | Unique clear; çapraz yok; yön match'i değiştirmez |
| ENG-04 | Joker tek/çoklu aday, T/L, iki şekil çatışması, 3 joker | Tutarlı tek şekil, stable tie-break, all-wild no match |
| ENG-05 | Bomba merkez/kenar/köşe/engel/boş | Doğru clipped set, engel korunur |
| ENG-06 | Şimşek H/V, engel/kenar/boş | Doğru ray; engelde durur |
| ENG-07 | Bomb↔lightning↔bomb chain, çakışma, circular targets | Her activation bir kez, stable order, unique scoring |
| ENG-08 | Çarpan match/indirect, iki çarpan aynı wave, ayrı wave | ×2 cap; geçmiş score değişmez |
| ENG-09 | 2/3/4/5+ cascade ve no arbitrary cap | Gerçek wave sayısı, per-wave score, moved gerçek |
| ENG-10 | Shift collision, blocked, occupied, boundary, no-match | Mevcut yön/çatışma sözleşmesi |
| ENG-11 | Terminal final budget, last-cell clear, early full | End after cascade; v4 spent slot; arz icat edilmez |
| ENG-12 | Overflow, malformed v4, unknown kind/axis, invalid config | Fail closed; original state |
| GEN-01 | Aynı seed/profile/config; boundary seeds | Byte/hash ve schedule parity |
| GEN-02 | 25/22/20 temel, 33/28/25 azami limit ve supply indices | 5/4/3 planlı özel taş; pencereler; final slot; no initial match |
| ENG-13 | 3/4/5+ combo bonus, son hamle, cap, early end, unused reserve | Tek grant; replay parity; terminal ve spent doğru |
| GEN-06 | İlk teklif, Easy ilk combo fırsatı; 10/15/22 yoğunluk | İlk hamle skor yolu; kalite probe ve no initial match |
| UI-05 | Yeşil circle, mor diamond, sarı mevcut çokgen; bonus hamle UI | Mevcut palette/footprint/ok korunur; gerçek grant bir kez |
| GEN-03 | Special tray'de saklama, farklı slot seçimi, rejected/retry | Aynı future stream indeksleri, taş kaybı/dupe yok |
| GEN-04 | Farklı seed ve distribution | Kısıtlar + ölçülmüş frekans; host RNG yok |
| GEN-05 | Candidate exhaustion, beam bound, deterministic fallback | Typed failure veya kayıtlı fallback; partial yok |
| PAR-01 | Dart/TS her move, wave, activation, moved, score, state hash | Executable parity %100; fixture checksum |
| PAR-02 | Fuzz/property (random legal ve invalid sequences) | Occupancy conservation, no duplicate, stable terminal |
| BE-01 | Tampered client score/manifest, old client, unknown ruleset | Authoritative replay / reject before entitlement |
| BE-02 | Concurrent writer, duplicate command, cutoff, 401 recovery | Existing security/idempotency ve PZD-62 fencing |
| BE-03 | Mixed legacy/v4 manifests, weekly publish, rollback | In-flight pin; epoch separation; replay korunur |
| BE-04 | Practice offline sync/guest link, records, badge/XP | Account isolation, no duplicate reward |
| UI-01 | Light/Dark, 5/6/7 board, rotate/layout/device sizes | Taş okunur; hit-test, reklam/slot/height stabil |
| UI-02 | 0/1/2/3/4/5+ combo playback ve chain | Doğru text, wave counter, exact score |
| UI-03 | Tap spam, background/restore, route/logout, ad interruption | No duplicate move/effects; no stale score/identity |
| UI-04 | Reduced motion, TalkBack/VoiceOver, localization | Semantic erişilebilirlik; aynı game result |
| AUD-01 | SFX preload, silent/focus, toggles, voice cancellation | No clipping, no stale sound, düşük latency |
| HAP-01 | iOS native/fallback + Android capable/fallback | One event, no spam, bağımsız toggle, lifecycle cancel |
| PERF-01 | Fiziksel release, düşük/orta/yüksek cihaz, 10 oyun | Frame/heap/latency budget ölçüm raporu |
| OBS-01 | Guest ve verified Log Gönder, HTTP201, Inspector, Crash Test | Fiziksel staging kanıtı, PASS olmadan release yok |
| REG-01 | PZD-50/59/53/54/55/56/61/62, ads ve share | Parity/records/banner/logout/calendar/badge/profile/auth regression yok |

Ek fixture zorunluluğu: Elle hazırlanmış en az bir gerçek 4-wave ve bir 5+ wave fixture veya profil geometrisi nedeniyle mümkün değilse exhaustive/constructive kanıt ve owner review; yalnızca fake UI event'i ile engine testi sayılmaz. Test-only larger board fixture varsa production profilinden ayrıldığını belirt. `golden --update` ile kabul edilmemiş değişiklikleri gizleme; baseline ve yeni golden ayrıdır. Her iki runtime aynı fixture corpus'unu çalıştırır, yalnız JSON karşılaştırıcı çalıştırmak parity kanıtı değildir.

## 17. Fazlara ayrılmış uygulama sırası (tek release hedefi)

| Faz | Çıktı | Kapı |
|---|---|---|
| A — Audit | actual HEAD, active manifest örneği, current architecture, baseline tests, constraints | no regression plan ve owner kararları |
| B — Contract | v4 schema, scoring, special semantics, generator config, fixtures | cross-runtime review, epoch/compatibility plan |
| C — Engine | Dart/TS v4 immutable resolution, replay, validation, property tests | parity %100, legacy golden unchanged |
| D — Generator | special schedule, deterministic search, bot simulation | distribution & CPU evidence; balance review |
| E — Presentation | shared Practice/Tournament animation, VFX, audio, haptic, settings | visual prototypes + physical UAT, accessible assets |
| F — Backend integration | registry, capability, manifest pin, score epoch, sync/records | security/PG/compat/rollback tests; no unapproved migration |
| G — Integrated UAT | complete 4 stones, full game, both OS, both modes, CI & Inspector | product owner sign-off |

Fazlar bağımsız inceleme/PR olarak yönetilebilir; dört özel taşın aynı public release kapsamına girmesi amaçlanır. Ara PR veya feature flag açık test build'i production aktivasyonu değildir. Client and backend PR merge sırası backward-compatible server support → compatible client → manifest rollout. Flag rollback: yeni v4 manifest publish stop; existing v4 replay alive; client VFX degraded/off switch yalnızca presentation. Legacy fallback'i v4 in-flight state'e uygulama. Staging migration varsa mevcut exact release-branch policy, plan/apply ayrı, backup, restore proof ve owner confirmation.

## 18. Owner UAT senaryosu ve Definition of Done

1. Practice Easy yeni oyun: 2–4. accepted move sonrası ilk special; normal placement sound, 2× BRAVO/3× HARİKA, en az bir bomb+lightning chain. Eğitim seed'i ve expected event transcript hazır olsun; ranked seed'e hile yok.
2. Tournament Easy aynı manifesti iki ayrı test hesabıyla aç: aynı accepted sequence → aynı future stone descriptor, score ve hash. Farklı legal hamlelerde stratejik sonuç farklı, schedule aynı. Full series completion, verified daily/weekly leaderboard, record. Background ~15 dk sonra resume, no duplicate/recovery leak. Guest/logout yalnızca Practice kayıtları.
3. Medium/Hard: 4/3 special budget, saklama, early finish, terminal slot, no wasted last-turn injection. Easy 5; tüm profillerde bonus cap, son hamlede bonus ve rezerv terminal fixture, yeniden başlatma ile no duplicate. High combo showcase test fixture, gerçek engine trace ile.
4. iOS fiziksel ve Android fiziksel: normal/bomb/lightning/multiplier ses ve haptic, toggles, silent/audio focus, reduced motion, 60Hz performance, no layout jump, no frame hang; network/offline/recovery.
5. Eski sürüm kayıtları/manifest/replay okunabilir. PZD-63 XP/level ve rozetler onaylı politika dışında değişmez. Ads frequency, share, profiles, auth, diagnostic flows unchanged.
6. Log Gönder iki hesap tipi, reportId + requestId Inspector; Crash Test; tüm CI SHA'ları aynı kabul edilen code HEAD'e bağlı; skipped ve NOT_RUN açık. Owner test onayı alınır; merge/release ayrıca onaylanır.

**Done değildir:** sadece güzel animasyon video kaydı, bot sonucu olmadan “kolaylaştırıldı”, simulator vibration, fake combo counter, client-only tests, screenshot'ta green CI, eski golden'ların yeniden yazılması, tamamlanmamış Inspector veya “sonra test ederiz”.

## 19. Cursor'a verilecek çalıştırma prompt'u

> `PUZZLE-DUEL-GAMEPLAY-2.0-TECHNICAL-SPEC.md` dosyasını ürün/teknik design input olarak tamamen oku. Her iki repo için AGENTS/.cursor, DEVELOPMENT-HISTORY ve SERVER-CONFIG mandatory gate'i uygula. Önce read-only audit yap; target ref/HEAD, mevcut active rules/generator/manifest, UI audio/haptic stack, records/XP coupling, diagnostics ve baseline fixture/test durumunu dosya/line/commit kanıtlarıyla raporla. Aday değerler ile bağlayıcı invariant'ları ayır; legacy 15/12/10 limitleri değiştirme; v4 için 25/22/20 temel, 33/28/25 azami limit, 10/15/22 başlangıç taşları, 5/4/3 özel taş ve sonlu bonus rezervi uygula. Sarı taşın mevcut renderer geometrisini doğrula; owner sekizgen dedi, kaynak altıgen gösteriyor, onaysız değişiklik yok. Combo bonus ve terminal/replay sözleşmesini test et; enerji barı ayrı karar. Release branch ve yeni Jira key uydurma. Owner'a yalnızca gerçekten yeni karar gerektiren maddeleri sun (score epoch, semantics/tuning, release target); simülasyon ile cevaplanabilecek soruları kendin ölç. Dört özel taşı aynı release kapsamına al; saf engine ve generator'ı Dart/TS parity ile uygula, eski sürümlerin canonical bytes'ına dokunma. Special activation closure tek wave, gerçek combo yalnız yeni match/shift dalgası; v4 yeni registry ve immutable manifests. Practice/Tournament aynı animation/audio/haptic adapter. Log Gönder mutlak no-regression, fiziksel staging + Inspector olmadan merge/Done yok. Tüm testler, golden, seeds, benchmark, UAT checklist, assets/license ve riskleri ekle. Her faz sonunda Geliştirme Özeti ve ledger güncelle. Owner onayı olmadan remote deploy/merge/migration/production flags yok. Sahte test başarısı, placeholder final sesler, hard-coded seed sonucu, scoring bypass veya geçici diagnostic disable yok.

## 20. Referanslar ve doğrulama kapsamı

Kaynaklar GitHub bağlantısı üzerinden `version/0.0.5` ref'inde okunmuştur; aşağıdaki SHA'lar **file blob SHA**, branch HEAD değildir. İlk root dosya yolu denemesi 404 verdi; gerçek path'ler repo dizin listelerinden bulunarak okundu. Bu analizde hiçbir repository kodu, Jira, ledger, server veya DB değiştirilmedi. Ledger'in tamamı bağlantıdan döndü, inceleme ilgili bölümlere odaklandı; Cursor geliştirme öncesi tamamını güncel ref'ten okumalı. Aktif canlı manifest, gerçek cihaz performansı, mevcut audio asset kalitesi, simulation ve UAT bu belge hazırlanırken çalıştırılmadı. Kaynaklar tarihsel kayıt içerir; canlı durum teyidi sayılmaz.

- Client [DEVELOPMENT-HISTORY.md](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/docs/DEVELOPMENT-HISTORY.md) — `e2055cbc550cb028d21cec431f6e41275b7d5dba`.
- Client [SERVER-CONFIG.md](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/docs/staging/SERVER-CONFIG.md) — `32081fdc9fc760231f065d7ee8e0bda6912b72c7`.
- Backend [SERVER-CONFIG.md](https://github.com/puzzle-duel/puzzle-duel-backend/blob/version/0.0.5/docs/staging/SERVER-CONFIG.md) — `3cac127c27990af9aea9f06b6b9d4f00fbe803b8`.
- Client [PZD-21 generator decisions](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/docs/engine/PZD-21-GENERATOR-DECISIONS.md) — `32eb55a38a54f8f221e0a30be296e23be3221a3a`.
- Client [PZD-20 resolution](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/docs/engine/PZD-20-RESOLUTION.md) — `1f4f4af3c7cc6d4b952039f440623ad97655c57c`.
- Client [generator](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/packages/puzzle_duel_rules/lib/src/challenge_generator.dart) — `72ca73b2c83b61f76b8fa24f7aad61dd536872ad`.
- Client [values](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/packages/puzzle_duel_rules/lib/src/values.dart) — `83b8e7f4675a339b7ca93cd15f88c846da7a48a9`.
- Client [match_shift](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/packages/puzzle_duel_rules/lib/src/match_shift.dart) — `1b876ae38f96b85348db73e6c030d269dabbc6c2`.
- Client [resolution](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/packages/puzzle_duel_rules/lib/src/resolution.dart) — `d28a1398f32e2c25dfc2846707e86defe2f1c245`.
- Backend [generator.mts](https://github.com/puzzle-duel/puzzle-duel-backend/blob/version/0.0.5/src/generator.mts) — `6da773bc028e5e3fa59deec639eb49aed7bff5cd`.
- Backend [v3 resolution](https://github.com/puzzle-duel/puzzle-duel-backend/blob/version/0.0.5/src/engine/core001v3/resolution.mts) — `753b87b0081d1478f51027b6e0ee3ae04f941cd1`.
- Client [v3 Tournament integration](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/docs/engine/CORE-001-V3-TOURNAMENT-INTEGRATION.md) — `93823a1de7abfcc8475c7c08deaa0307f7480a3f`.

**Son karar:** Puzzle Duel'in eğlencesi daha yüksek sayılar göstermekten değil, oyuncunun akıllı hamlesinin gerçek ve anlaşılır karşılığını vermekten gelir. Yeni motor fırsat üretir; oyuncu fırsatı kullanır; ses, animasyon ve titreşim sonucu yaşatır. Bütün bu katmanlar aynı deterministik engine sonucunu anlatır.

### Revizyon 1.1 ek kaynakları (6 Aralık 2026)

- [piece_glyph.dart](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/apps/mobile/lib/presentation/widgets/piece_glyph.dart) — `e978d6b73524bff4a8a766fbc42f516fca86279b`; `triangle` domain → hexagon presentation.
- [game_tokens.dart](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/apps/mobile/lib/theme/game_tokens.dart) — `bdac23166a3bd2e18fa0e9d241b3e925b18a1930`; normal shape fill renkleri.
- [premium_shape_materials.dart](https://github.com/puzzle-duel/puzzle-duel-client/blob/version/0.0.5/apps/mobile/lib/presentation/widgets/premium_shape_materials.dart) — `d3073da8b9c652d38982bc40e2dda22860999372`; premium material mapping.
- Revizyon yalnız yerel teknik şartnameyi günceller. Kaynak kodu, ledger, Jira, sunucu ve DB değişikliği yapılmadı. Simülasyon, canlı manifest doğrulaması ve fiziksel UAT NOT_RUN.