import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

// Temporary draft-PR evidence: export only the public package lockfile after
// Flutter's normal pub get. Remove this test once the resolved lock is committed.
void main() {
  test('dependency resolution evidence', () {
    final lock = File('pubspec.lock').readAsBytesSync();
    final encoded = base64Encode(lock);
    for (var offset = 0; offset < encoded.length; offset += 1200) {
      final end = offset + 1200 < encoded.length ? offset + 1200 : encoded.length;
      // ignore: avoid_print
      print('PZD_AD_LOCK:${encoded.substring(offset, end)}');
    }
    expect(utf8.decode(lock), contains('google_mobile_ads:'));
    expect(utf8.decode(lock), contains('firebase_remote_config:'));
  });
}
