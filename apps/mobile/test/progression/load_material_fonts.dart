import 'dart:io';

import 'package:flutter/services.dart';

/// Loads real Roboto + MaterialIcons so golden UAT sheets render readable
/// TR/EN glyphs instead of tofu (□) placeholders.
Future<void> loadMaterialFontsForGoldens() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null || flutterRoot.isEmpty) {
    throw StateError(
      'FLUTTER_ROOT is required to load material fonts for goldens',
    );
  }
  final fontsDir = '$flutterRoot/bin/cache/artifacts/material_fonts';

  Future<ByteData> load(String fileName) async {
    final bytes = await File('$fontsDir/$fileName').readAsBytes();
    return ByteData.view(bytes.buffer);
  }

  final roboto = FontLoader('Roboto')
    ..addFont(load('Roboto-Regular.ttf'))
    ..addFont(load('Roboto-Medium.ttf'))
    ..addFont(load('Roboto-Bold.ttf'));
  await roboto.load();

  final icons = FontLoader('MaterialIcons')
    ..addFont(load('MaterialIcons-Regular.otf'));
  await icons.load();
}
