import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../tournament/local_kv_store.dart';
import '../tournament/practice_identity.dart';
import '../tournament/practice_store.dart';
import 'pzd_ad_frequency_controller.dart';

/// Local-only stable identity; no raw scope or session ID enters ad storage.
String adCompletionDigest(String domain, String identity) =>
    sha256.convert(utf8.encode('$domain\u0000$identity')).toString();

/// Reconcile Practice records committed before the previous process died,
/// without importing games from before monetization activation. Recovery
/// cannot create a presentation boundary; only a fresh game can do that.
final class PzdAdPracticeRecovery {
  static const markerName = 'ad_practice_activation_v1.json';

  static Future<void> reconcile({
    required LocalKvStore adStore,
    required Iterable<LocalKvStore> practiceStores,
    required PzdAdFrequencyController ledger,
    required DateTime bootTime,
  }) async {
    try {
      final bootMs = bootTime.toUtc().millisecondsSinceEpoch;
      final marker = await adStore.read(markerName);
      if (marker == null) {
        await adStore.writeAtomic(markerName, jsonEncode({
          'version': 1,
          'activatedAtMs': bootMs,
        }));
        // No retrospective import on first activation.
        return;
      }
      final raw = jsonDecode(marker);
      if (raw is! Map || raw['version'] != 1 ||
          raw['activatedAtMs'] is! int) {
        return;
      }
      final activated = raw['activatedAtMs'] as int;
      if (activated <= 0 || activated > bootMs) return;
      const prefix = 'practice-records-';
      const suffix = '.json';
      for (final store in practiceStores) {
        try {
          for (final name in await store.listFileNames()) {
            if (!name.startsWith(prefix) || !name.endsWith(suffix)) continue;
            final scope = PracticeIdentityScope.tryParseStorageKey(
              name.substring(prefix.length, name.length - suffix.length),
            );
            if (scope == null) continue;
            try {
              final content = await store.read(name);
              if (content == null) continue;
              final records = jsonDecode(content);
              if (records is! List) continue;
              for (final item in records) {
                if (item is! Map || item['source'] != 'local_practice') continue;
                final record = PracticeRecord.tryParse(item);
                if (record == null || !record.sessionId.startsWith('practice-') ||
                    record.terminalReason.isEmpty) {
                  continue;
                }
                final time = DateTime.tryParse(record.completedAt);
                if (time == null) continue;
                final ms = time.toUtc().millisecondsSinceEpoch;
                if (ms < activated || ms >= bootMs) continue;
                await ledger.recordCompletion(adCompletionDigest(
                  'practice', '${scope.storageKey}:${record.sessionId}',
                ));
              }
            } catch (_) {
              // A corrupt history file must never prevent normal game startup.
            }
          }
        } catch (_) {
          // An unavailable guest slot must not block other slots.
        }
      }
    } catch (_) {
      // Do not overwrite unknown recovery marker formats or affect gameplay.
    }
  }
}
