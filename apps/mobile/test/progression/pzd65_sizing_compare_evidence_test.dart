import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/level_frame_artwork.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

import 'load_material_fonts.dart';

/// Per-mode isolated frames for owner sizing compare (not production layout).
bool get _force =>
    Platform.environment['PZD_FORCE_PROFILE_FRAME_GOLDENS'] == '1';

Directory get _evidenceDir => Directory(
      '${Directory.current.path}/../../docs/design/'
      'player-level-frame-prototypes/pzd-65/sizing-compare-evidence');

Future<Uint8List> _avatarPng() async {
  const size = 128.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final c = const Offset(size / 2, size / 2);
  canvas.drawCircle(c, size / 2, Paint()..color = const Color(0xFF1A2438));
  canvas.drawCircle(c.translate(0, 6), 46, Paint()..color = const Color(0xFFD7A57A));
  canvas.drawOval(
    Rect.fromCenter(center: c.translate(0, -28), width: 88, height: 52),
    Paint()..color = const Color(0xFF3A2A1E),
  );
  canvas.drawCircle(c.translate(-14, 0), 5, Paint()..color = const Color(0xFF1B1B1B));
  canvas.drawCircle(c.translate(14, 0), 5, Paint()..color = const Color(0xFF1B1B1B));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

Future<void> _captureMode(
  WidgetTester tester, {
  required String fileName,
  required double layout,
  required double paint,
  required double photo,
  required Uint8List avatar,
}) async {
  const tier = ProfileFrameTier.legendary;
  final spec = LevelFrameAssetCatalog.specForTier(tier);
  final side = layout > paint ? layout : paint;
  await tester.binding.setSurfaceSize(Size(side + 40, side + 40));
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: GameTokens.bgDeep,
      ),
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: const Key('mode-capture'),
            child: SizedBox(
              width: layout,
              height: layout,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  LevelFrameArtwork(
                    spec: spec,
                    frameSize: paint,
                    photoSizeOverride: photo,
                    child: Image.memory(
                      avatar,
                      width: photo,
                      height: photo,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
  await expectLater(
    find.byKey(const Key('mode-capture')),
    matchesGoldenFile('goldens/geometry_gate/$fileName'),
  );
  final golden = File(
    '${Directory.current.path}/test/progression/goldens/geometry_gate/$fileName',
  );
  if (golden.existsSync()) {
    await golden.copy('${_evidenceDir.path}/$fileName');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadMaterialFontsForGoldens();
    if (_force && !_evidenceDir.existsSync()) {
      _evidenceDir.createSync(recursive: true);
    }
  });

  testWidgets('mode A historical 120/148 (pre–Option C evidence)', (tester) async {
    if (!_force) return;
    // Production is now Option C 253/104; this capture is historical compare only.
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.profilePaintSize, 253);
    expect(ProfileFrame.profilePhotoSize, 104);
    final avatar = await _avatarPng();
    final photo = LevelFrameAssetCatalog.photoSizeForFrame(
      LevelFrameAssetCatalog.specForTier(ProfileFrameTier.legendary),
      148,
    );
    await _captureMode(
      tester,
      fileName: 'mode_a_prod_equiv_legendary_dark.png',
      layout: 120,
      paint: 148,
      photo: photo,
      avatar: avatar,
    );
  }, skip: !_force);

  testWidgets('mode B strict 120 contain', (tester) async {
    if (!_force) return;
    final avatar = await _avatarPng();
    final photo = LevelFrameAssetCatalog.photoSizeForFrame(
      LevelFrameAssetCatalog.specForTier(ProfileFrameTier.legendary),
      120,
    );
    await _captureMode(
      tester,
      fileName: 'mode_b_strict120_legendary_dark.png',
      layout: 120,
      paint: 120,
      photo: photo,
      avatar: avatar,
    );
  }, skip: !_force);

  testWidgets('mode C alpha 253/104 proposal', (tester) async {
    if (!_force) return;
    final avatar = await _avatarPng();
    await _captureMode(
      tester,
      fileName: 'mode_c_alpha253_legendary_dark.png',
      layout: LevelFrameAssetCatalog.profileArtworkSquareFor104,
      paint: LevelFrameAssetCatalog.profileArtworkSquareFor104,
      photo: 104,
      avatar: avatar,
    );
  }, skip: !_force);
}
