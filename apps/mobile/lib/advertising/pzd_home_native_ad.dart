import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/game_tokens.dart';
import '../tournament/tournament_copy.dart';
import 'pzd_ad_configuration.dart';
import 'pzd_ad_manager.dart';
import 'pzd_ad_sdk.dart';

/// Home scroll native card. Collapsed spacing matches the previous 32dp gap
/// between the daily challenge and the Leaderboard / Practice actions.
/// A late fill animates in; no-fill, timeout and failure leave no ad slot.
final class PzdHomeNativeAd extends StatefulWidget {
  const PzdHomeNativeAd({super.key});

  static const collapsedGap = 32.0;
  static const loadedGap = 24.0;

  @override
  State<PzdHomeNativeAd> createState() => _PzdHomeNativeAdState();
}

final class _PzdHomeNativeAdState extends State<PzdHomeNativeAd> {
  PzdAdManager? _manager;
  PzdNativeHandle? _ad;
  int _epoch = 0;
  int _generation = -1;
  bool _permitted = false;
  bool _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final manager = PzdAdScope.of(context);
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    final permitted = manager?.unitId(PzdAdPlacement.homeNative) != null;
    final generation = manager?.generation ?? -1;
    if (!identical(manager, _manager) ||
        current != _active ||
        permitted != _permitted ||
        generation != _generation) {
      _manager = manager;
      _active = current;
      _permitted = permitted;
      _generation = generation;
      _release();
      _schedule();
    }
  }

  void _release() {
    _epoch++;
    final old = _ad;
    _ad = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      PzdAdManager.log('ads_homeNative_disposed');
    }
  }

  void _schedule() {
    final manager = _manager;
    if (manager == null || !_active) return;
    final epoch = _epoch;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || epoch != _epoch || !_active) return;
      unawaited(_load(epoch));
    });
  }

  Future<void> _load(int epoch) async {
    final manager = _manager;
    if (manager == null) return;
    if (!_permitted) {
      await manager.initializeIfSafe(
        () =>
            mounted &&
            _active &&
            epoch == _epoch &&
            (ModalRoute.of(context)?.isCurrent ?? true),
      );
      return;
    }
    final copy = TournamentCopy.of(context);
    final ad = await manager.loadNative(
      attributionLabel: copy.pick('Advertisement', 'Reklam'),
      stillActive: () =>
          mounted &&
          epoch == _epoch &&
          _active &&
          (ModalRoute.of(context)?.isCurrent ?? true),
    );
    if (!mounted ||
        epoch != _epoch ||
        !_active ||
        manager.unitId(PzdAdPlacement.homeNative) == null) {
      ad?.dispose();
      return;
    }
    if (ad == null) return;
    setState(() => _ad = ad);
  }

  @override
  void dispose() {
    _epoch++;
    _ad?.dispose();
    _ad = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 280);
    final child = ad == null || !_active
        ? const SizedBox(
            key: Key('home-native-collapsed'),
            height: PzdHomeNativeAd.collapsedGap,
          )
        : Padding(
            key: const Key('home-native-ad'),
            padding: const EdgeInsets.symmetric(
              vertical: PzdHomeNativeAd.loadedGap,
            ),
            child: Semantics(
              label: TournamentCopy.of(context).pick('Advertisement', 'Reklam'),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(GameTokens.radiusLg),
                child: ColoredBox(
                  color: GameTokens.surface,
                  child: SizedBox(
                    height: ad.height,
                    width: double.infinity,
                    child: ad.view(),
                  ),
                ),
              ),
            ),
          );
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
