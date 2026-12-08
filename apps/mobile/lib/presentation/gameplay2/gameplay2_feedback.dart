import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Candidate SFX event ids for Gameplay 2.0 (assets TBD / license gate O7).
enum Gameplay2SfxId {
  place,
  reject,
  clear,
  wild,
  bomb,
  lightning,
  multiplier,
  combo,
  bonus,
}

/// Maps timeline events to SFX ids. Does not play audio itself.
List<Gameplay2SfxId> sfxPlanFor(Gameplay2Timeline timeline) {
  final out = <Gameplay2SfxId>[];
  for (final e in timeline.events) {
    switch (e.kind) {
      case Gameplay2EventKind.placementAccepted:
        out.add(Gameplay2SfxId.place);
      case Gameplay2EventKind.clearImpact:
        out.add(Gameplay2SfxId.clear);
      case Gameplay2EventKind.specialActivation:
        out.add(switch (e.activationKind) {
          V4PieceKind.wild => Gameplay2SfxId.wild,
          V4PieceKind.bomb => Gameplay2SfxId.bomb,
          V4PieceKind.lightning => Gameplay2SfxId.lightning,
          V4PieceKind.multiplier => Gameplay2SfxId.multiplier,
          _ => Gameplay2SfxId.clear,
        });
      case Gameplay2EventKind.comboAnnounce:
        out.add(Gameplay2SfxId.combo);
      case Gameplay2EventKind.bonusGrant:
        out.add(Gameplay2SfxId.bonus);
      default:
        break;
    }
  }
  return out;
}

/// Best-effort haptic plan. Failures must never affect move outcomes.
Future<void> playHapticForEvent(
  Gameplay2Event event, {
  required bool enabled,
}) async {
  if (!enabled) return;
  try {
    switch (event.kind) {
      case Gameplay2EventKind.placementAccepted:
        await HapticFeedback.selectionClick();
      case Gameplay2EventKind.clearImpact:
        await HapticFeedback.mediumImpact();
      case Gameplay2EventKind.comboAnnounce:
        await HapticFeedback.heavyImpact();
      case Gameplay2EventKind.specialActivation:
        await HapticFeedback.lightImpact();
      default:
        break;
    }
  } catch (_) {
    // Capability/platform gaps are non-fatal.
  }
}
