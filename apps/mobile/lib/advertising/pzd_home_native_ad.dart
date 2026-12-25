import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../tournament/tournament_copy.dart';
import 'pzd_ad_configuration.dart';
import 'pzd_ad_manager.dart';
import 'pzd_ad_sdk.dart';
import 'pzd_native_ad_container.dart';

/// Home scroll native card. When ads are not requested the previous 32dp gap
/// remains. Once a request is allowed, the card keeps a stable height through
/// skeleton, NativeAd and motto fallback. A retry keeps the fallback visible
/// until a new NativeAd is ready.
final class PzdHomeNativeAd extends StatefulWidget {
  const PzdHomeNativeAd({super.key, this.slotId = 'home'});

  static const collapsedGap = 32.0;
  static const loadedGap = 24.0;

  /// Distinguishes concurrent NativeAd cards so state and handles stay isolated.
  final String slotId;

  static double reservedHeight(double adHeight) => loadedGap * 2 + adHeight;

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
  bool _failed = false;
  bool _loading = false;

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
      _release(keepFailure: _failed || _ad != null);
      _schedule();
    }
  }

  void _release({required bool keepFailure}) {
    _epoch++;
    final old = _ad;
    _ad = null;
    _loading = false;
    if (!keepFailure) _failed = false;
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
    if (mounted && epoch == _epoch && !_failed) {
      setState(() => _loading = true);
    }
    final copy = TournamentCopy.of(context);
    PzdNativeHandle? ad;
    try {
      ad = await manager.loadNative(
        attributionLabel: copy.pick('Advertisement', 'Reklam'),
        stillActive: () =>
            mounted &&
            epoch == _epoch &&
            _active &&
            (ModalRoute.of(context)?.isCurrent ?? true),
      );
    } catch (_) {
      ad = null;
    }
    if (!mounted ||
        epoch != _epoch ||
        !_active ||
        manager.unitId(PzdAdPlacement.homeNative) == null) {
      ad?.dispose();
      return;
    }
    if (ad == null) {
      setState(() {
        _ad = null;
        _loading = false;
        _failed = true;
      });
      return;
    }
    setState(() {
      _ad = ad;
      _loading = false;
      _failed = false;
    });
  }

  @override
  void dispose() {
    _epoch++;
    _ad?.dispose();
    _ad = null;
    super.dispose();
  }

  PzdNativeAdVisualState? get _visualState {
    if (!_active || !_permitted) return null;
    if (_ad != null) return PzdNativeAdVisualState.loaded;
    if (_failed) return PzdNativeAdVisualState.fallback;
    if (_loading) return PzdNativeAdVisualState.loading;
    return PzdNativeAdVisualState.loading;
  }

  @override
  Widget build(BuildContext context) {
    final visual = _visualState;
    if (visual == null) {
      return SizedBox(
        key: widget.slotId == 'home'
            ? const Key('home-native-collapsed')
            : Key('home-native-collapsed-${widget.slotId}'),
        height: PzdHomeNativeAd.collapsedGap,
      );
    }
    final ad = _ad;
    final height = ad?.height ?? pzdHomeNativeAdHeight;
    final copy = TournamentCopy.of(context);
    return Padding(
      key: Key(
        visual == PzdNativeAdVisualState.loaded
            ? (widget.slotId == 'home'
                  ? 'home-native-ad'
                  : 'home-native-ad-${widget.slotId}')
            : 'home-native-slot-${widget.slotId}',
      ),
      padding: const EdgeInsets.symmetric(vertical: PzdHomeNativeAd.loadedGap),
      child: PzdNativeAdContainer(
        slotId: widget.slotId,
        state: visual,
        height: height,
        advertisementLabel: copy.pick('Advertisement', 'Reklam'),
        ad: ad?.view(),
      ),
    );
  }
}
