/// Canonical JSON + SHA-256 for core-001.v4 (parity integrity, not ranked authenticity).
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'types.dart';

const int kV4JsonMaxSafeInteger = 9007199254740991;

final class V4CanonicalJsonException implements Exception {
  V4CanonicalJsonException(this.message);
  final String message;
  @override
  String toString() => 'V4CanonicalJsonException($message)';
}

String canonicalJsonV4(Object? value) {
  final buffer = StringBuffer();
  _write(buffer, value);
  return buffer.toString();
}

String stateHashV4(V4GameState state) {
  if (state.rulesVersion != kCore001V4) {
    throw V4CanonicalJsonException('stateHashV4 requires core-001.v4');
  }
  return sha256
      .convert(utf8.encode(canonicalJsonV4(state.toJson())))
      .toString();
}

String sha256HexOfUtf8V4(String canonical) =>
    sha256.convert(utf8.encode(canonical)).toString();

void _write(StringBuffer out, Object? value) {
  if (value == null) {
    out.write('null');
    return;
  }
  if (value is bool) {
    out.write(value ? 'true' : 'false');
    return;
  }
  if (value is int) {
    if (value < -kV4JsonMaxSafeInteger || value > kV4JsonMaxSafeInteger) {
      throw V4CanonicalJsonException('integer out of JSON-safe range');
    }
    out.write(value.toString());
    return;
  }
  if (value is double) {
    throw V4CanonicalJsonException('floating-point values are rejected');
  }
  if (value is String) {
    _writeString(out, value);
    return;
  }
  if (value is List) {
    out.write('[');
    for (var i = 0; i < value.length; i++) {
      if (i > 0) out.write(',');
      _write(out, value[i]);
    }
    out.write(']');
    return;
  }
  if (value is Map) {
    final entries = <MapEntry<String, Object?>>[];
    for (final entry in value.entries) {
      final key = entry.key;
      if (key is! String) {
        throw V4CanonicalJsonException('non-string object key');
      }
      entries.add(MapEntry(key, entry.value as Object?));
    }
    entries.sort((a, b) => _utf8KeyCompare(a.key, b.key));
    out.write('{');
    for (var i = 0; i < entries.length; i++) {
      if (i > 0) out.write(',');
      _writeString(out, entries[i].key);
      out.write(':');
      _write(out, entries[i].value);
    }
    out.write('}');
    return;
  }
  throw V4CanonicalJsonException('unsupported JSON value type');
}

void _writeString(StringBuffer out, String value) {
  for (final unit in value.codeUnits) {
    if (unit > 0x7f) {
      throw V4CanonicalJsonException('non-ASCII string content');
    }
  }
  out.write('"');
  for (final code in value.codeUnits) {
    if (code == 0x22) {
      out.write('\\"');
    } else if (code == 0x5c) {
      out.write('\\\\');
    } else if (code <= 0x1f) {
      out.write('\\u00${code.toRadixString(16).padLeft(2, '0')}');
    } else {
      out.writeCharCode(code);
    }
  }
  out.write('"');
}

int _utf8KeyCompare(String a, String b) {
  final aa = utf8.encode(a);
  final bb = utf8.encode(b);
  final n = aa.length < bb.length ? aa.length : bb.length;
  for (var i = 0; i < n; i++) {
    final d = aa[i] - bb[i];
    if (d != 0) return d;
  }
  return aa.length - bb.length;
}
