import 'dart:convert';

import 'local_kv_store.dart';

/// Durable record of a definitively rejected advance command.
///
/// Unknown outcomes are not stored here; those keep the original pending key.
final class AdvanceRejectRecord {
  const AdvanceRejectRecord({
    required this.scopeKey,
    required this.seriesId,
    required this.ordinal,
    required this.idempotencyKey,
    required this.attempt,
  });

  final String scopeKey;
  final String seriesId;
  final int ordinal;
  final String idempotencyKey;
  final int attempt;

  Map<String, Object?> toJson() => {
    'scopeKey': scopeKey,
    'seriesId': seriesId,
    'ordinal': ordinal,
    'idempotencyKey': idempotencyKey,
    'attempt': attempt,
  };

  static AdvanceRejectRecord? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final scopeKey = raw['scopeKey']?.toString();
    final seriesId = raw['seriesId']?.toString();
    final ordinal = raw['ordinal'];
    final key = raw['idempotencyKey']?.toString();
    final attempt = raw['attempt'];
    if (scopeKey == null ||
        seriesId == null ||
        ordinal is! int ||
        key == null ||
        attempt is! int) {
      return null;
    }
    return AdvanceRejectRecord(
      scopeKey: scopeKey,
      seriesId: seriesId,
      ordinal: ordinal,
      idempotencyKey: key,
      attempt: attempt,
    );
  }
}

final class AdvanceRecoveryStore {
  AdvanceRecoveryStore(this._kv);

  static const fileName = 'pzd-advance-reject.json';
  final LocalKvStore _kv;

  String slot(String scopeKey, String seriesId, int ordinal) =>
      '$scopeKey|$seriesId|$ordinal';

  Future<Map<String, AdvanceRejectRecord>> load() async {
    final raw = await _kv.read(fileName);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, AdvanceRejectRecord>{};
      decoded.forEach((key, value) {
        final record = AdvanceRejectRecord.tryParse(value);
        if (record != null) out[key.toString()] = record;
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<void> save(Map<String, AdvanceRejectRecord> records) async {
    final encoded = <String, Object?>{
      for (final entry in records.entries) entry.key: entry.value.toJson(),
    };
    await _kv.writeAtomic(fileName, jsonEncode(encoded));
  }
}

/// First attempt keeps the historical deterministic key so in-flight unknown
/// retries stay compatible. Later attempts after a definitive rejection use a
/// bounded suffix. Backend idempotency keys are limited to 128 characters.
String advanceIdempotencyKey({
  required String seriesId,
  required int ordinal,
  required int attempt,
}) {
  if (attempt <= 1) return 'advance-$seriesId-$ordinal';
  return 'advance-$seriesId-$ordinal-r$attempt';
}
