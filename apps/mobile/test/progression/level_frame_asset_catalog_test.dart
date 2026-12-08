import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catalog maps all ten tiers and assets load from bundle', () async {
    for (final tier in ProfileFrameTier.values) {
      final spec = LevelFrameAssetCatalog.specForTier(tier);
      expect(spec.key, tier.wire);
      expect(spec.widthPx, greaterThan(0));
      expect(spec.heightPx, greaterThan(0));
      expect(spec.minApertureDiameterPx, lessThan(spec.avgApertureDiameterPx));
      expect(
        LevelFrameAssetCatalog.assetPathForTier(tier),
        'assets/level_frames/${tier.wire}.png',
      );

      final data = await rootBundle.load(spec.assetPath);
      final bytes = data.buffer.asUint8List();
      expect(bytes.length, greaterThan(1000));
      expect(bytes[0], 0x89);
      expect(bytes[1], 0x50);
      expect(bytes[2], 0x4E);
      expect(bytes[3], 0x47);

      final file = File('assets/level_frames/${tier.wire}.png');
      if (file.existsSync()) {
        final result = await Process.run('shasum', ['-a', '256', file.path]);
        expect(result.exitCode, 0);
        final sha = result.stdout.toString().split(' ').first.trim();
        expect(sha, spec.sha256, reason: tier.wire);
      }
    }
  });

  test('badge prestige maps onto matching six frame assets only', () {
    for (final prestige in BadgePrestige.values) {
      final key = LevelFrameAssetCatalog.assetKeyForBadgePrestige(prestige);
      expect(key, prestige.wire);
      final spec = LevelFrameAssetCatalog.specForBadgePrestige(prestige);
      expect(spec, isNotNull);
      expect(spec!.key, prestige.wire);
    }
    expect(BadgePrestige.tryParse('neutral'), isNull);
    expect(BadgePrestige.tryParse('legendary'), isNull);
    expect(BadgePrestige.tryParse('immortal'), isNull);
    expect(BadgePrestige.tryParse('infinity'), isNull);
  });

  test('alpha gate: 253 keeps >=104 photo; 36 cannot host 28', () {
    for (final tier in ProfileFrameTier.values) {
      final spec = LevelFrameAssetCatalog.specForTier(tier);
      final at253 = LevelFrameAssetCatalog.photoSizeForFrame(
        spec,
        LevelFrameAssetCatalog.profileArtworkSquareFor104,
      );
      final at36 = LevelFrameAssetCatalog.photoSizeForFrame(spec, 36);
      expect(at253, greaterThanOrEqualTo(104));
      expect(at36, lessThan(28));
      expect(
        LevelFrameAssetCatalog.squareForTargetPhoto(spec, 28),
        greaterThan(36),
      );
    }
  });
}
