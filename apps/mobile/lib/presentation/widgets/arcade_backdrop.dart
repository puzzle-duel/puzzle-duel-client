import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Shared application backdrop.
///
/// Default [celestial] atmosphere (Puzzle Duel — Tanrıların Puzzle Oyunu):
/// cloud-only WebP over deep navy / purple with subtle golden light and an
/// adaptive center scrim. Decorative wash circles are not used.
///
/// Practice and Tournament play use the default celestial layer. Other
/// tournament routes can pass [celestial] false.
/// Static layers only — no animation, blur, or saveLayer.
final class ArcadeBackdrop extends StatelessWidget {
  const ArcadeBackdrop({
    super.key,
    required this.child,
    this.celestial = true,
  });

  static const String cloudAssetPath = 'assets/branding/celestial_clouds.webp';

  final Widget child;

  /// When false, paints an opaque plain shell without clouds (gameplay only).
  final bool celestial;

  @override
  Widget build(BuildContext context) {
    if (!celestial) {
      return ColoredBox(
        color: GameTokens.bgDeep,
        child: child,
      );
    }

    final dark = Theme.of(context).brightness != Brightness.light;
    // Opaque GameTokens.bgDeep base keeps route transitions fail-closed and
    // matches existing UX opacity regressions.
    return ColoredBox(
      color: dark ? GameTokens.bgDeep : const Color(0xFFE8ECF6),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.hardEdge,
        children: [
          const IgnorePointer(child: _CelestialAtmosphere()),
          // Edge clouds stay visible; center is darker for readable chrome.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.05,
                  colors: dark
                      ? const [
                          Color(0xCC070B14),
                          Color(0x66070B14),
                          Color(0x14070B14),
                        ]
                      : const [
                          Color(0xB3F3F5F8),
                          Color(0x66F3F5F8),
                          Color(0x14F3F5F8),
                        ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          // Transparent Material keeps ListTile/ink above the opaque stack.
          Material(
            type: MaterialType.transparency,
            child: child,
          ),
        ],
      ),
    );
  }
}

final class _CelestialAtmosphere extends StatelessWidget {
  const _CelestialAtmosphere();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness != Brightness.light;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [
                      Color(0xFF070816),
                      Color(0xFF12102A),
                      Color(0xFF1A1038),
                      Color(0xFF0B1224),
                    ]
                  : const [
                      Color(0xFFE8ECF6),
                      Color(0xFFD9DFF0),
                      Color(0xFFC9C6E6),
                      Color(0xFFE6EAF4),
                    ],
            ),
          ),
        ),
        Opacity(
          opacity: dark ? 0.90 : 0.58,
          child: Image.asset(
            ArcadeBackdrop.cloudAssetPath,
            key: const Key('app-celestial-clouds'),
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.35),
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.55, -0.75),
              radius: 1.15,
              colors: [
                (dark ? GameTokens.scoreGlow : const Color(0xFFC9A227))
                    .withValues(alpha: dark ? 0.14 : 0.10),
                Colors.transparent,
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.7, 0.15),
              radius: 0.95,
              colors: [
                const Color(0xFF6B4C9A).withValues(alpha: dark ? 0.18 : 0.08),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
    );
  }
}
