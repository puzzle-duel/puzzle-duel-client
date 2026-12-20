import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Filled action button that keeps its layout while a network action runs.
///
/// Loading disables taps, ripple and duplicate presses. The label stays in the
/// tree at zero opacity so width and height do not change.
final class PzdLoadingButton extends StatelessWidget {
  const PzdLoadingButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.loading = false,
    this.semanticLabel,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool loading;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = !loading && onPressed != null;
    final button = FilledButton(
      onPressed: enabled ? onPressed : null,
      child: loading
          ? Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: 0, child: child),
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: reduceMotion ? 0.75 : null,
                    color: GameTokens.bgDeep,
                  ),
                ),
              ],
            )
          : child,
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      liveRegion: loading,
      child: button,
    );
  }
}
