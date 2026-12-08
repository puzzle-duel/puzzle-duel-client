import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';

/// Compatibility alias for the shared [ArcadeBackdrop] celestial shell.
///
/// Prefer [ArcadeBackdrop] at call sites. Kept so Studio surface-QA samples and
/// older imports resolve to the single shared component (no second asset copy).
final class ProfileCelestialBackdrop extends StatelessWidget {
  const ProfileCelestialBackdrop({super.key, required this.child});

  static const String cloudAssetPath = ArcadeBackdrop.cloudAssetPath;

  final Widget child;

  @override
  Widget build(BuildContext context) => ArcadeBackdrop(child: child);
}
