# STAGING TURNAVA HAMLE GECİKMESİ — GÖZLEMLENEBİLİRLİK SÖZLEŞMESİ

## PROBLEM
Pratik modda hamle akıcı; staging turnuva modunda kullanıcı hamleyi dokunduktan **1–2 saniye** sonra ekranda görüyor. **Mekanik / animasyon / turnuva kuralları değiştirilmeyecek.** Önce ölç, sonra ilgili katmanda düzelt.

## CLIENT — BİR HAMLE = BİR TRACE
Her kabul edilen turnuva tap'i güvenli 128-bit hex `traceId` üretir. `Stopwatch` monoton saatinden alınan `durationMs` değerleri tap anından itibaren **kümülatiftir**; frame-render zamanı değildir.

| operation | ölçüm anı |
| --- | --- |
| `move_tap_accepted` | guard kontrolleri geçilip işlem alındığı an |
| `move_writer_checked` | canlı writer oturumu doğrulandı / yenileme denendi |
| `move_command_returned` | POST commands `Future` tamamlandı |
| `move_board_reloaded` | GET board + yanıt değerlendirmesi tamamlandı |
| `move_animation_arming` | authoritative resolution uygulamasından hemen önce |
| `move_resolution_applied` | authoritative resolution uygulamasından hemen sonra |
| `move_pipeline_returned` | komut işlem bloğu bitti (animasyonun bitmesi DEĞİL) |

### PZD-57 prediction pipeline (staging opt-in only)

Flag: `--dart-define=PZD_TOURNAMENT_PREDICTION=true` (default **OFF**). Flag OFF preserves the table above and RC wait-for-POST behavior.

When ON, additional privacy-safe phases (same `LogCode.httpCompleted` + `traceId`, no boards/payloads/tokens):

| operation | ölçüm anı |
| --- | --- |
| `move_prediction_completed` | yerel motor tahmini bitti |
| `move_animation_arming` | AnimationScript arm (HTTP öncesi) |
| `move_animation_first_frame` | AccessibleBoard `playScript` — ilk görünür kare |
| `move_animation_finished` | `completeResolution` — animasyon bitti |
| `move_command_enqueued` | FIFO kuyruğa alındı |
| `move_queue_wait` | HTTP başlamadan önceki kuyruk beklemesi |
| `move_board_embedded` | gömülü authoritativeBoard kabul |
| `move_authoritative_confirmed` | kuyruk başı onaylandı |
| `move_reconciliation_match` / `_mismatch` / `_reject` / `_unknown` | uzlaştırma sonucu |
| `move_input_unlocked` | resolution bitişi / giriş serbest |

Prediction ON: `move_tap_accepted` motor tahmininden **önce** başlar; `move_animation_arming` HTTP’den önce gelir. Faz adları `^[a-zA-Z0-9_-]{1,64}$` ile backend report-store ile uyumludur.

Staging'de `UatApi` POST command ve GET board HTTP complete olayları, aynı `traceId` ile iki farklı `requestId` içerir. Bunların `durationMs` değerleri **her ayrı HTTP request'in client toplam süresidir**. Backend Oracle `http-diagnostics.log` aynı `requestId` için backend `durationMs` ölçer.

Denklem (her HTTP request için): **client_ms − server_ms = client network + connection + transport/body decode + diğer client HTTP overhead**. Bu fark Flutter rendering süresi değildir; sıfırdan biraz küçük fark saat/ölçüm sınırlarıyla mümkündür.

Bir hamlenin görünen beklemesi: `move_animation_arming` ≈ writer session wait + command HTTP + board HTTP + aradaki client işlem süreleri. Eşleştirme için oyuncu ID, token, board, seri ID, idempotency key, koordinat veya ham payload toplamayın.

## LOG GÖNDER
Staging build'de Ayarlar > **Log Gönder (UAT)** zorunludur. Ring buffer: 300 olay / 256KiB / 2 saat, process-local. Gönderim: son **64** uygun olay (backend max64); terminale bağlanma şartı yok. **Uygulama öldüyse veya yeni process başladıysa önceki process'in RAM event'leri artık mevcut değildir.** Açıkça eksik rapor uyarısı verilmeli; geçmişe dönük süre uydurulmamalı.

Önceden oynanmış bir oturumun, instrumentation eklenmeden önceki olayları geri kazanılamaz. Bu telemetri ancak yeni build ile yapılan hamlelerde veri üretir.

## SERVER / ACTION
Backend draft PR #48: `PZD Staging Move Latency (read-only)`, `report_id` (UUID) alır. Oracle'da tutulan journal event'i ve HTTP metadata eşleştirmesi Oracle içinde yapılır. Public GitHub output: yalnız `n/p50/p95/max` yuvarlanmış süre ve aşama istatistikleri. Ham log, traceId, requestId, playerId, token ve payload gösterilmez.

Journald erişilemezse veya log retention dolduysa `REPORT_NOT_AVAILABLE` sonucu, gerçek bir gecikme ölçümü **DEĞİLDİR**. Workflow gerçek staging ortamında doğrulanmadan gate PASS sayılmaz.

## ACCEPTANCE GATE
1. Staging iOS ve Android: Log Gönder + Crash Test görünür; Log Gönder 201/reportId.
2. Tek bir hareketin en az `move_tap_accepted`, `move_command_returned`, `move_board_reloaded`, `move_animation_arming` fazları aynı trace altında bulunur.
3. POST commands ve GET board her biri farklı requestId fakat aynı traceId taşır.
4. Aynı requestId Oracle backend kaydında eşleşir; delta raporlanır.
5. Kayıp yanıt / 401 / 409 / timeout: hamle sonuçları ve retry mantığı aynı kalır, loglar exception/secret içermez.
6. Flutter analyze, ilgili testler ve staging cihaz UAT PASS olmadan merge/deploy yok.
7. Production derlemede staging move fazları / manuel diagnostic butonları devre dışı.
