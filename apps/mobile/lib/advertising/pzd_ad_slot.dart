import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../tournament/tournament_copy.dart';
import 'pzd_ad_configuration.dart';
import 'pzd_ad_manager.dart';
import 'pzd_ad_sdk.dart';

/// One owned SDK banner per active placement; filters and other parent
/// rebuilds do not replace it. An unavailable ad occupies no layout space.
final class PzdAdSlot extends StatelessWidget {
  const PzdAdSlot({
    super.key,
    required this.placement,
    this.topGap = 0,
    this.horizontalPadding = 20,
  });
  final PzdAdPlacement placement;
  final double topGap;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final manager = PzdAdScope.of(context);
    if (manager == null) return const SizedBox.shrink();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    return LayoutBuilder(builder: (context, constraints) {
      final width = (constraints.maxWidth - horizontalPadding * 2).floor();
      final rectangle = placement == PzdAdPlacement.practiceSelection;
      final labelHeight = MediaQuery.textScalerOf(context).scale(11) * 1.6 + 4;
      final enough = constraints.maxWidth.isFinite &&
          width >= (rectangle ? 300 : 200) &&
          (!rectangle || constraints.maxHeight >= 250 + labelHeight + topGap);
      return _BannerOwner(
        manager: manager,
        placement: placement,
        width: enough ? width : 0,
        active: current && enough,
        generation: manager.generation,
        permitted: manager.unitId(placement) != null,
        topGap: topGap,
      );
    });
  }
}

final class _BannerOwner extends StatefulWidget {
  const _BannerOwner({
    required this.manager,
    required this.placement,
    required this.width,
    required this.active,
    required this.generation,
    required this.permitted,
    required this.topGap,
  });
  final PzdAdManager manager;
  final PzdAdPlacement placement;
  final int width;
  final bool active;
  final int generation;
  final bool permitted;
  final double topGap;
  @override
  State<_BannerOwner> createState() => _BannerOwnerState();
}

final class _BannerOwnerState extends State<_BannerOwner> {
  PzdBannerHandle? _ad;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(_BannerOwner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.manager != widget.manager ||
        oldWidget.placement != widget.placement ||
        oldWidget.width != widget.width ||
        oldWidget.active != widget.active ||
        oldWidget.generation != widget.generation ||
        oldWidget.permitted != widget.permitted) {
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
      PzdAdManager.log('ads_${widget.placement.name}_disposed');
    }
  }

  void _schedule() {
    if (!widget.active) return;
    final epoch = _epoch;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || epoch != _epoch || !widget.active) return;
      unawaited(_load(epoch));
    });
  }

  Future<void> _load(int epoch) async {
    final manager = widget.manager;
    if (!widget.permitted) {
      if (widget.placement == PzdAdPlacement.homeBanner) {
        await manager.initializeIfSafe(() =>
          mounted && widget.active &&
          (ModalRoute.of(context)?.isCurrent ?? true),
        );
      }
      return;
    }
    final ad = await manager.loadBanner(
      widget.placement,
      widget.width,
      stillActive: () => mounted && epoch == _epoch && widget.active &&
          (ModalRoute.of(context)?.isCurrent ?? true),
    );
    if (!mounted || epoch != _epoch || !widget.active ||
        manager.unitId(widget.placement) == null) {
      ad?.dispose();
      return;
    }
    if (ad == null) return;
    if (ad.width > widget.width) {
      ad.dispose();
      return;
    }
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
    if (!widget.active || !widget.permitted || ad == null) {
      return const SizedBox.shrink();
    }
    final copy = TournamentCopy.of(context);
    return Padding(
      padding: EdgeInsets.only(top: widget.topGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(copy.pick('Advertisement', 'Reklam'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11)),
          const SizedBox(height: 4),
          SizedBox(
            width: ad.width.toDouble(),
            height: ad.height.toDouble(),
            child: ad.view(),
          ),
        ],
      ),
    );
  }
}
