import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Map<String, Object?>> assets;
  late String manifestText;

  setUpAll(() {
    final file = _manifestFile();
    manifestText = file.readAsStringSync();
    final json = jsonDecode(manifestText) as Map<String, Object?>;
    assets = [
      for (final item in json['assets']! as List<Object?>)
        (item! as Map).cast<String, Object?>(),
    ];
  });

  test('manifest lists the twelve bundled assets and no personal paths', () {
    expect(assets, hasLength(12));
    expect(manifestText.contains('/Users/'), isFalse);
    expect(manifestText.contains('Downloads'), isFalse);
    final destinations = assets.map((item) => item['destination']).toSet();
    expect(destinations, hasLength(12));
    final explosions = assets
        .where((item) => item['role'] == 'celestial_ascension_explosion')
        .map((item) => item['sha256'])
        .toList();
    expect(explosions, [
      '71fe9ab5b3986451a23d70238b0ea26f42eb69ba267fc5166df9eed37e9b3d03',
      'f1b1de483178e951ad322ea1d064194a8375d88d81e86a928413cd2205010e32',
      '56c0cc42c6a1999fbe35167143b7dd3ad3f9d53bd1ddccf6137159ab9d2d887c',
      '441d4ef89a736a3319730bfcf79ad6c71d8209c5c9e97861ffd3fcef6e3c105b',
      '0b3bb6b1373c77eda28bee8d28cf3eb1126206ba673042676d2c400bab407209',
    ]);
  });

  test('committed bytes match the manifest checksum and WAV header', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final item in assets) {
      final destination = item['destination']! as String;
      final bytes = _assetFile(destination).readAsBytesSync();
      expect(sha256.convert(bytes).toString(), item['sha256']);
      expect(bytes.length, item['bytes']);
      final info = _WavInfo.parse(bytes);
      expect(info.sampleRate, item['sample_rate']);
      expect(info.channels, item['channels']);
      expect(info.bitsPerSample, item['bits_per_sample']);
      expect(info.frames, item['frames']);
      expect(info.audioFormat, 1);
      final durationMs = info.frames / info.sampleRate * 1000;
      expect(
        durationMs,
        closeTo((item['duration_ms']! as num).toDouble(), 0.01),
      );
      expect(pubspec, contains(destination.replaceFirst('apps/mobile/', '')));
    }
  });

  test('bundle keys load the same bytes', () async {
    for (final item in assets) {
      final bundled = await rootBundle.load(item['bundle_key']! as String);
      final bytes = bundled.buffer.asUint8List(
        bundled.offsetInBytes,
        bundled.lengthInBytes,
      );
      expect(sha256.convert(bytes).toString(), item['sha256']);
    }
  });
}

File _manifestFile() {
  const relative = '../../docs/engine/PZD-64-AUDIO-ASSET-MANIFEST.json';
  final fromPackage = File(relative);
  if (fromPackage.existsSync()) return fromPackage;
  return File('docs/engine/PZD-64-AUDIO-ASSET-MANIFEST.json');
}

File _assetFile(String destination) {
  final fromPackage = File('../../$destination');
  if (fromPackage.existsSync()) return fromPackage;
  final stripped = destination.replaceFirst('apps/mobile/', '');
  return File(stripped);
}

final class _WavInfo {
  const _WavInfo({
    required this.audioFormat,
    required this.channels,
    required this.sampleRate,
    required this.bitsPerSample,
    required this.frames,
  });

  final int audioFormat;
  final int channels;
  final int sampleRate;
  final int bitsPerSample;
  final int frames;

  static _WavInfo parse(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    if (bytes.length < 44) {
      throw StateError('wav too small');
    }
    var offset = 12;
    int? format;
    int? channels;
    int? rate;
    int? bits;
    int? dataBytes;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = data.getUint32(offset + 4, Endian.little);
      final start = offset + 8;
      if (id == 'fmt ' && start + 16 <= bytes.length) {
        format = data.getUint16(start, Endian.little);
        channels = data.getUint16(start + 2, Endian.little);
        rate = data.getUint32(start + 4, Endian.little);
        bits = data.getUint16(start + 14, Endian.little);
      } else if (id == 'data') {
        dataBytes = size;
      }
      offset = start + size + (size.isOdd ? 1 : 0);
    }
    if (format == null ||
        channels == null ||
        rate == null ||
        bits == null ||
        dataBytes == null ||
        rate == 0) {
      throw StateError('wav header incomplete');
    }
    final block = channels * (bits ~/ 8);
    return _WavInfo(
      audioFormat: format,
      channels: channels,
      sampleRate: rate,
      bitsPerSample: bits,
      frames: dataBytes ~/ block,
    );
  }
}
