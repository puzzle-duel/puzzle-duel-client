import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';

const _progressFrames = <double>[0.0, 0.1, 0.25, 0.5, 0.75, 0.9, 1.0];
const _underlay = Color(0xFFFF00B4);

Future<ui.Image> _capture(WidgetTester tester, GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
  return image!;
}

Future<int> _underlayPixels(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final bytes = data!.buffer.asUint8List();
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    final r = bytes[i];
    final g = bytes[i + 1];
    final b = bytes[i + 2];
    if (r > 180 && b > 100 && g < 60) count++;
  }
  return count;
}

void main() {
  setUp(CelestialCloudTextures.instance.reset);

  testWidgets('production cloud frames cover, reverse, and leave no leak', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final loaded = await tester.runAsync(
      () => CelestialCloudTextures.instance.ensureLoaded(),
    );
    expect(loaded, isTrue);

    final out = Directory('/opt/cursor/artifacts/cloud-frames');
    out.createSync(recursive: true);

    for (final progress in _progressFrames) {
      final key = GlobalKey();
      final textures = CelestialCloudTextures.instance;
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: _underlay),
                CustomPaint(
                  painter: CelestialCloudPainter(
                    upperLeft: textures.upperLeft,
                    upperRight: textures.upperRight,
                    lowerLeft: textures.lowerLeft,
                    lowerRight: textures.lowerRight,
                    progress: progress,
                    reduceMotion: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final image = await _capture(tester, key);
      final leaks = await tester.runAsync(() => _underlayPixels(image));
      final png = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.png),
      );
      final label = progress.toStringAsFixed(2).replaceAll('.', '');
      File('${out.path}/progress_$label.png')
          .writeAsBytesSync(png!.buffer.asUint8List());

      // ignore: avoid_print
      print('progress $progress underlay pixels $leaks');
      if (progress == 0) {
        expect(leaks, 390 * 844);
      }
      if (progress == 0.25) {
        expect(leaks, lessThan(390 * 844));
        expect(leaks, greaterThan(390 * 844 * 0.35));
      }
      if (progress == 1) {
        expect(leaks, 0);
      }
      image.dispose();
    }
  });

  testWidgets('reduced motion still covers the underlay at progress 1', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => CelestialCloudTextures.instance.ensureLoaded());
    final key = GlobalKey();
    final textures = CelestialCloudTextures.instance;
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: _underlay),
              CustomPaint(
                painter: CelestialCloudPainter(
                  upperLeft: textures.upperLeft,
                  upperRight: textures.upperRight,
                  lowerLeft: textures.lowerLeft,
                  lowerRight: textures.lowerRight,
                  progress: 1,
                  reduceMotion: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final image = await _capture(tester, key);
    final leaks = await tester.runAsync(() => _underlayPixels(image));
    expect(leaks, 0);
    image.dispose();
  });
}
