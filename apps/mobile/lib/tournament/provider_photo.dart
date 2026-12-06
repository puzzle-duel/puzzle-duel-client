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
    if (uri.hasPort && uri.port != 443) return false;
    final host = uri.host.toLowerCase();
    final allowedHost = host == 'lh3.googleusercontent.com' ||
        host == 'lh4.googleusercontent.com' ||
        host == 'lh5.googleusercontent.com' ||
        host == 'lh6.googleusercontent.com';
    if (!allowedHost) return false;
    // Reject redirect/open-proxy shaped query keys; Image.network must not
    // follow unsafe outbound redirects from non-allowlisted hosts.
    for (final key in uri.queryParameters.keys) {
      final lower = key.toLowerCase();
      if (lower.contains('token') ||
          lower.contains('access') ||
          lower.contains('secret') ||
          lower.contains('password') ||
          lower.contains('auth') ||
          lower.contains('redirect') ||
          lower.contains('continue') ||
          lower.contains('url')) {
        return false;
      }
    }
    return true;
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
                  // Keyed by URL so a change/logout/switch never keeps a prior
                  // frame via gapless playback across accounts or blocked rows.
                  key: ValueKey<String>(url!),
                  url,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  gaplessPlayback: false,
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
