import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

enum PzdLoadingButtonVariant { filled, outlined, text, tonal }

/// Action button that keeps its layout while a network action runs.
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
    this.variant = PzdLoadingButtonVariant.filled,
    this.icon,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool loading;
  final String? semanticLabel;
  final PzdLoadingButtonVariant variant;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = !loading && onPressed != null;
    final label = loading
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
                  color: variant == PzdLoadingButtonVariant.filled
                      ? GameTokens.bgDeep
                      : GameTokens.scoreGlow,
                ),
              ),
            ],
          )
        : child;
    final button = switch (variant) {
      PzdLoadingButtonVariant.filled =>
        icon == null
            ? FilledButton(onPressed: enabled ? onPressed : null, child: label)
            : FilledButton.icon(
                onPressed: enabled ? onPressed : null,
                icon: icon!,
                label: label,
              ),
      PzdLoadingButtonVariant.tonal => FilledButton.tonal(
        onPressed: enabled ? onPressed : null,
        child: label,
      ),
      PzdLoadingButtonVariant.outlined =>
        icon == null
            ? OutlinedButton(
                onPressed: enabled ? onPressed : null,
                child: label,
              )
            : OutlinedButton.icon(
                onPressed: enabled ? onPressed : null,
                icon: icon!,
                label: label,
              ),
      PzdLoadingButtonVariant.text => TextButton(
        onPressed: enabled ? onPressed : null,
        child: label,
      ),
    };
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      liveRegion: loading,
      child: button,
    );
  }
}

/// Compact icon action with an in-place progress indicator.
final class PzdLoadingIconButton extends StatelessWidget {
  const PzdLoadingIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.loading = false,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final Widget icon;
  final bool loading;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = !loading && onPressed != null;
    return IconButton(
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
      icon: loading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: reduceMotion ? 0.75 : null,
              ),
            )
          : icon,
    );
  }
}
