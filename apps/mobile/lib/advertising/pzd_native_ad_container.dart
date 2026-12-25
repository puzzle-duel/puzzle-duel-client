import 'package:material_ui/material_ui.dart';

import '../theme/game_tokens.dart';

/// Visual states for a reserved NativeAd card. Collapsed (ads not requested)
/// stays outside this container so Home keeps the previous 32dp gap.
enum PzdNativeAdVisualState { loading, loaded, fallback }

/// Shared NativeAd card chrome. Loading, loaded and fallback occupy the same
/// height so surrounding Home content does not jump. The loaded child is the
/// SDK NativeAd view; this widget never restyles the creative as app content.
final class PzdNativeAdContainer extends StatefulWidget {
  const PzdNativeAdContainer({
    super.key,
    required this.state,
    required this.height,
    this.ad,
    this.advertisementLabel,
    this.slotId = 'home',
  });

  static const mottoTitle = 'Her hamle, yeni bir meydan okuma.';
  static const mottoBrand = 'PUZZLE DUEL';
  static const mottoSubtitle = 'Düşün. Eşleştir. Temizle. Zirveye ulaş.';
  static const iconAsset = 'assets/branding/app_icon_master_1024.png';

  final PzdNativeAdVisualState state;
  final double height;
  final Widget? ad;
  final String? advertisementLabel;
  final String slotId;

  @override
  State<PzdNativeAdContainer> createState() => _PzdNativeAdContainerState();
}

final class _PzdNativeAdContainerState extends State<PzdNativeAdContainer> {
  PzdNativeAdVisualState? _previous;

  @override
  void didUpdateWidget(PzdNativeAdContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _previous = oldWidget.state;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // Platform NativeAd views must leave the tree immediately; crossfade only
    // the Flutter skeleton and motto surfaces.
    final involvesAd =
        widget.state == PzdNativeAdVisualState.loaded ||
        _previous == PzdNativeAdVisualState.loaded;
    final duration = reduceMotion || involvesAd
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return SizedBox(
      key: Key('native-ad-container-${widget.slotId}'),
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(GameTokens.radiusLg),
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[...previousChildren, ?currentChild],
            );
          },
          child: KeyedSubtree(
            key: ValueKey<PzdNativeAdVisualState>(widget.state),
            child: switch (widget.state) {
              PzdNativeAdVisualState.loading => PzdNativeAdSkeleton(
                slotId: widget.slotId,
              ),
              PzdNativeAdVisualState.loaded => _LoadedNativeAd(
                ad: widget.ad,
                advertisementLabel: widget.advertisementLabel,
                slotId: widget.slotId,
              ),
              PzdNativeAdVisualState.fallback => PzdNativeAdMottoFallback(
                slotId: widget.slotId,
              ),
            },
          ),
        ),
      ),
    );
  }
}

final class _LoadedNativeAd extends StatelessWidget {
  const _LoadedNativeAd({
    required this.ad,
    required this.advertisementLabel,
    required this.slotId,
  });

  final Widget? ad;
  final String? advertisementLabel;
  final String slotId;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: advertisementLabel,
      child: ColoredBox(
        key: Key('native-ad-loaded-$slotId'),
        color: GameTokens.surface,
        child: ad ?? const SizedBox.expand(),
      ),
    );
  }
}

/// Brand fallback shown after no-fill or load failure. Not an ad and not
/// tappable as a call to action.
final class PzdNativeAdMottoFallback extends StatelessWidget {
  const PzdNativeAdMottoFallback({super.key, this.slotId = 'home'});

  final String slotId;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Semantics(
        label:
            '${PzdNativeAdContainer.mottoTitle} ${PzdNativeAdContainer.mottoBrand}. ${PzdNativeAdContainer.mottoSubtitle}',
        child: DecoratedBox(
          key: Key('native-ad-fallback-$slotId'),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0B1224), Color(0xFF16102C), Color(0xFF10182C)],
            ),
          ),
          child: Stack(
            children: [
              const Positioned(
                top: -36,
                right: -20,
                child: _GlowOrb(color: Color(0x665CE1E6), size: 140),
              ),
              const Positioned(
                bottom: -48,
                left: -24,
                child: _GlowOrb(color: Color(0x66B533E9), size: 160),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            PzdNativeAdContainer.iconAsset,
                            width: 36,
                            height: 36,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            PzdNativeAdContainer.mottoBrand,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: GameTokens.accent,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const Text(
                      PzdNativeAdContainer.mottoTitle,
                      style: TextStyle(
                        color: GameTokens.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 56,
                      height: 3,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        gradient: const LinearGradient(
                          colors: [GameTokens.accent, GameTokens.diamondFill],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      PzdNativeAdContainer.mottoSubtitle,
                      style: TextStyle(
                        color: GameTokens.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

/// Placeholder blocks that mirror NativeAd media, icon, headline and CTA.
final class PzdNativeAdSkeleton extends StatefulWidget {
  const PzdNativeAdSkeleton({super.key, this.slotId = 'home'});

  final String slotId;

  @override
  State<PzdNativeAdSkeleton> createState() => _PzdNativeAdSkeletonState();
}

final class _PzdNativeAdSkeletonState extends State<PzdNativeAdSkeleton>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller?.dispose();
      _controller = null;
      return;
    }
    _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = _controller;
    final body = DecoratedBox(
      key: Key('native-ad-skeleton-${widget.slotId}'),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF152038), Color(0xFF1A1430)],
        ),
      ),
      child: const Padding(
        padding: EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SkeletonBlock(width: 72, height: 10, radius: 6),
            SizedBox(height: 10),
            Expanded(child: _SkeletonBlock(radius: 12)),
            SizedBox(height: 12),
            Row(
              children: [
                _SkeletonBlock(width: 40, height: 40, radius: 8),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SkeletonBlock(height: 12, radius: 6),
                      SizedBox(height: 8),
                      _SkeletonBlock(width: 120, height: 10, radius: 6),
                    ],
                  ),
                ),
                SizedBox(width: 10),
                _SkeletonBlock(width: 64, height: 32, radius: 10),
              ],
            ),
          ],
        ),
      ),
    );
    if (animation == null) return body;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final t = animation.value;
            return LinearGradient(
              begin: Alignment(-1.4 + 2.8 * t, 0),
              end: Alignment(-0.4 + 2.8 * t, 0),
              colors: const [
                Color(0xFF1C2B48),
                Color(0xFF3A4E78),
                Color(0xFF1C2B48),
              ],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: body,
    );
  }
}

final class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({this.width, this.height, this.radius = 8});

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width ?? double.infinity,
      height: height ?? double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: GameTokens.surfaceHigh,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}
