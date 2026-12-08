import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';

void main() {
  test('profile square is ceil of worst-case alpha S(104 inscribed)', () {
    var maxRequired = 0.0;
    for (final tier in ProfileFrameTier.values) {
      final spec = LevelFrameAssetCatalog.specForTier(tier);
      final required = LevelFrameAssetCatalog.squareForTargetPhoto(spec, 104);
      if (required > maxRequired) maxRequired = required;
      // Compact 36 cannot host a 28 inscribed photo for any tier.
      final for28 = LevelFrameAssetCatalog.squareForTargetPhoto(spec, 28);
      expect(for28, greaterThan(36));
      final photoAt36 =
          LevelFrameAssetCatalog.photoSizeForFrame(spec, 36);
      expect(photoAt36, lessThan(28));
    }
    expect(maxRequired, closeTo(252.38, 0.05));
    expect(LevelFrameAssetCatalog.profileArtworkSquareFor104, 253);
    // Owner Option C production.
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.profilePaintSize, 253);
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactOuterSize, 36);
  });

  test('at profile 253 every tier keeps inscribed aperture >= 104', () {
    for (final tier in ProfileFrameTier.values) {
      final spec = LevelFrameAssetCatalog.specForTier(tier);
      final aperture = LevelFrameAssetCatalog.photoSizeForFrame(
        spec,
        LevelFrameAssetCatalog.profileArtworkSquareFor104,
      );
      expect(
        aperture,
        greaterThanOrEqualTo(104),
        reason: '${tier.wire}: aperture $aperture < 104 at square 253',
      );
    }
  });
}
