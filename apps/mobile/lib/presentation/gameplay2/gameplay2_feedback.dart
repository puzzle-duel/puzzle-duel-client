import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';

export 'gameplay2_audio.dart';
export 'gameplay2_haptics.dart';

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
        break;
      case Gameplay2EventKind.specialActivation:
        await HapticFeedback.lightImpact();
      case Gameplay2EventKind.bonusGrant:
        await HapticFeedback.mediumImpact();
      default:
        break;
    }
  } catch (_) {
    // Capability/platform gaps are non-fatal.
  }
}
