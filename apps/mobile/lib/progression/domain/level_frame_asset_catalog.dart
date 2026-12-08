import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

/// Canonical PZD-65 final artwork paths and measured aperture metadata.
///
/// Source: `PZD-65_ARTWORK_MANIFEST.md` + `apps/mobile/assets/level_frames/*.png`.
/// Alpha measurements: `docs/design/PZD-65-ALPHA-GEOMETRY-MEASUREMENTS.json`.
/// Do not redraw, recolor, crop, or replace these files.
final class LevelFrameAssetCatalog {
  const LevelFrameAssetCatalog._();

  static const String assetDirectory = 'assets/level_frames';

  /// Shared profile square that keeps a **104** inscribed photo for every tier
  /// while showing the full PNG with [BoxFit.contain].
  ///
  /// Derived as max over tiers of
  /// `104 / minApertureDiameter * max(widthPx, heightPx)` from alpha mask
  /// measurements (worst case: infinity → 252.38). Ceil → 253.
  static const double profileArtworkSquareFor104 = 253;

  /// Compact leaderboard layout slot remains Option A **36**.
  /// Full artwork + 28 px photo would require ~57–68 px (see geometry report);
  /// that size is **not** applied without owner approval.
  static const double compactLayoutSquare = 36;

  /// Badge prestige → shared level-frame asset key (wire ID parity).
  static String? assetKeyForBadgePrestige(BadgePrestige prestige) =>
      prestige.wire;

  static String assetPathForTier(ProfileFrameTier tier) =>
      '$assetDirectory/${tier.wire}.png';

  static String assetPathForBadgePrestige(BadgePrestige prestige) =>
      '$assetDirectory/${prestige.wire}.png';

  static LevelFrameAssetSpec specForTier(ProfileFrameTier tier) =>
      _byKey[tier.wire]!;

  static LevelFrameAssetSpec? specForBadgePrestige(BadgePrestige prestige) =>
      _byKey[prestige.wire];

  /// BoxFit.contain scale when fitting the PNG into a square of [frameSize].
  static double containScale(LevelFrameAssetSpec spec, double frameSize) {
    final scaleW = frameSize / spec.widthPx;
    final scaleH = frameSize / spec.heightPx;
    return scaleW < scaleH ? scaleW : scaleH;
  }

  /// Inscribed transparent diameter at [frameSize] (safe circular well).
  static double photoSizeForFrame(LevelFrameAssetSpec spec, double frameSize) {
    final scale = containScale(spec, frameSize);
    return spec.minApertureDiameterPx * scale;
  }

  /// Square size required so inscribed aperture equals [targetPhoto] for [spec].
  static double squareForTargetPhoto(
    LevelFrameAssetSpec spec,
    double targetPhoto,
  ) {
    return (targetPhoto / spec.minApertureDiameterPx) *
        (spec.widthPx > spec.heightPx ? spec.widthPx : spec.heightPx);
  }

  /// Measured metadata (alpha threshold > 8). Checksums match the manifest.
  static const Map<String, LevelFrameAssetSpec> _byKey = {
    'neutral': LevelFrameAssetSpec(
      key: 'neutral',
      widthPx: 333,
      heightPx: 375,
      minApertureDiameterPx: 183,
      avgApertureDiameterPx: 219,
      apertureBBoxWidthPx: 222,
      apertureBBoxHeightPx: 195,
      outerInkWidthPx: 317,
      outerInkHeightPx: 358,
      sha256:
          'ccfe9ec1c4ee684403b2c6e59e287b6a7c6a27c949e2c8c4172a407490df5b3f',
    ),
    'bronze': LevelFrameAssetSpec(
      key: 'bronze',
      widthPx: 354,
      heightPx: 367,
      minApertureDiameterPx: 176,
      avgApertureDiameterPx: 219,
      apertureBBoxWidthPx: 212,
      apertureBBoxHeightPx: 198,
      outerInkWidthPx: 338,
      outerInkHeightPx: 351,
      sha256:
          '6f188917468f403064fbed1b5349e26a00602ac6c468cb4142d8b93a166bfd28',
    ),
    'silver': LevelFrameAssetSpec(
      key: 'silver',
      widthPx: 348,
      heightPx: 355,
      minApertureDiameterPx: 163,
      avgApertureDiameterPx: 218.3,
      apertureBBoxWidthPx: 222,
      apertureBBoxHeightPx: 199,
      outerInkWidthPx: 332,
      outerInkHeightPx: 339,
      sha256:
          'cfcee3f89a6d35ae7ae5fd2c120a747d6a20c55836797b3cede8dd03ca4782d8',
    ),
    'gold': LevelFrameAssetSpec(
      key: 'gold',
      widthPx: 349,
      heightPx: 405,
      minApertureDiameterPx: 190,
      avgApertureDiameterPx: 219.6,
      apertureBBoxWidthPx: 224,
      apertureBBoxHeightPx: 196,
      outerInkWidthPx: 333,
      outerInkHeightPx: 389,
      sha256:
          '7476a37fb133e48fb96a23a0f3cc84a80ce8448cc7f99847b0cfea4bf6df302c',
    ),
    'platinum': LevelFrameAssetSpec(
      key: 'platinum',
      widthPx: 341,
      heightPx: 392,
      minApertureDiameterPx: 177,
      avgApertureDiameterPx: 219.3,
      apertureBBoxWidthPx: 221,
      apertureBBoxHeightPx: 186,
      outerInkWidthPx: 325,
      outerInkHeightPx: 376,
      sha256:
          '042fce4637c45ce486b716924dc715961f4f5dcf2b1247763b06a327d30753b2',
    ),
    'diamond': LevelFrameAssetSpec(
      key: 'diamond',
      widthPx: 362,
      heightPx: 403,
      minApertureDiameterPx: 171,
      avgApertureDiameterPx: 218.7,
      apertureBBoxWidthPx: 222,
      apertureBBoxHeightPx: 187,
      outerInkWidthPx: 346,
      outerInkHeightPx: 387,
      sha256:
          'de0969e87b62ad8d2002898babd4203b88b3eaad425cc0fadac4be7708eccf8b',
    ),
    'legendary': LevelFrameAssetSpec(
      key: 'legendary',
      widthPx: 353,
      heightPx: 396,
      minApertureDiameterPx: 183,
      avgApertureDiameterPx: 216.7,
      apertureBBoxWidthPx: 216,
      apertureBBoxHeightPx: 184,
      outerInkWidthPx: 337,
      outerInkHeightPx: 380,
      sha256:
          '9c13bedbd640d917ea8e7e1a1a28eae869b19e3fbafd80b4182522e02d520054',
    ),
    'mythic': LevelFrameAssetSpec(
      key: 'mythic',
      widthPx: 356,
      heightPx: 396,
      minApertureDiameterPx: 178,
      avgApertureDiameterPx: 218.4,
      apertureBBoxWidthPx: 223,
      apertureBBoxHeightPx: 185,
      outerInkWidthPx: 340,
      outerInkHeightPx: 380,
      sha256:
          '22ed17b14242555dc538a0cf95dd715a7b76cb681946715eb827d89750f4e01d',
    ),
    'immortal': LevelFrameAssetSpec(
      key: 'immortal',
      widthPx: 359,
      heightPx: 406,
      minApertureDiameterPx: 178,
      avgApertureDiameterPx: 218.1,
      apertureBBoxWidthPx: 223,
      apertureBBoxHeightPx: 187,
      outerInkWidthPx: 343,
      outerInkHeightPx: 390,
      sha256:
          '09b334ec483f7850ae95d521dddd2f7696ac752c7c9571e50b899e58752dc9fa',
    ),
    'infinity': LevelFrameAssetSpec(
      key: 'infinity',
      widthPx: 355,
      heightPx: 381,
      minApertureDiameterPx: 157,
      avgApertureDiameterPx: 214,
      apertureBBoxWidthPx: 210,
      apertureBBoxHeightPx: 191,
      outerInkWidthPx: 339,
      outerInkHeightPx: 365,
      sha256:
          'bcba50eacfc86ee2e758f9d36909a44ca352a7fdc3ca151f341aa81225219d3e',
    ),
  };
}

/// Immutable measured metadata for one PZD-65 frame PNG.
final class LevelFrameAssetSpec {
  const LevelFrameAssetSpec({
    required this.key,
    required this.widthPx,
    required this.heightPx,
    required this.minApertureDiameterPx,
    required this.avgApertureDiameterPx,
    required this.apertureBBoxWidthPx,
    required this.apertureBBoxHeightPx,
    required this.outerInkWidthPx,
    required this.outerInkHeightPx,
    required this.sha256,
  });

  final String key;
  final int widthPx;
  final int heightPx;
  final double minApertureDiameterPx;
  final double avgApertureDiameterPx;
  final double apertureBBoxWidthPx;
  final double apertureBBoxHeightPx;
  final int outerInkWidthPx;
  final int outerInkHeightPx;
  final String sha256;

  String get assetPath => '${LevelFrameAssetCatalog.assetDirectory}/$key.png';

  /// Square required for a target inscribed photo with full PNG visible.
  double squareForTargetPhoto(double targetPhoto) =>
      LevelFrameAssetCatalog.squareForTargetPhoto(this, targetPhoto);
}
