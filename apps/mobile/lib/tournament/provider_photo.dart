import 'package:material_ui/material_ui.dart';

/// Read-only provider profile photo (Google HTTPS URL) or neutral person icon.
/// Uses Flutter's built-in [Image.network] / [ImageCache]; no custom LRU.
final class ProviderPhoto extends StatelessWidget {
  const ProviderPhoto({
    super.key,
    required this.photoUrl,
    this.size = 40,
    this.semanticLabel = 'profile photo',
  });

  final String? photoUrl;
  final double size;
  final String semanticLabel;

  static bool isAllowedProviderPhotoUrl(String? url) {
    if (url == null || url.isEmpty || url.length > 2048) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    final host = uri.host.toLowerCase();
    return host == 'lh3.googleusercontent.com' ||
        host == 'lh4.googleusercontent.com' ||
        host == 'lh5.googleusercontent.com' ||
        host == 'lh6.googleusercontent.com';
  }

  /// Clears Flutter's global image cache on logout / account switch.
  static void clearImageCache() {
    try {
      final cache = PaintingBinding.instance.imageCache;
      cache.clear();
      cache.clearLiveImages();
    } catch (_) {
      // Binding may be unavailable in some unit-test teardown paths.
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    final allowed = isAllowedProviderPhotoUrl(url);
    return Semantics(
      label: semanticLabel,
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: allowed
              ? Image.network(
                  url!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (context, error, stackTrace) =>
                      _NeutralPersonIcon(size: size),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return _NeutralPersonIcon(size: size);
                  },
                )
              : _NeutralPersonIcon(size: size),
        ),
      ),
    );
  }
}

final class _NeutralPersonIcon extends StatelessWidget {
  const _NeutralPersonIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(Icons.person, size: size * 0.62, color: color),
    );
  }
}
