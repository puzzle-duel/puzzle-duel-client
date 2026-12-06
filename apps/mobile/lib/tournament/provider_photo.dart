import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only provider profile photo (Google HTTPS URL) or neutral person icon.
/// Uses a redirect-checked fetch into Flutter's [ImageCache]; no custom LRU.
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
    if (uri == null) return false;
    return isAllowedProviderPhotoUri(uri);
  }

  /// Allowlisted HTTPS Google picture hosts only (each redirect hop).
  static bool isAllowedProviderPhotoUri(Uri uri) {
    if (uri.scheme != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.hasPort && uri.port != 443) return false;
    final host = uri.host.toLowerCase();
    final allowedHost = host == 'lh3.googleusercontent.com' ||
        host == 'lh4.googleusercontent.com' ||
        host == 'lh5.googleusercontent.com' ||
        host == 'lh6.googleusercontent.com';
    if (!allowedHost) return false;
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

  /// Fetches bytes while validating every HTTP redirect destination.
  /// Throws on unsafe/off-allowlist redirects so the UI fails closed.
  @visibleForTesting
  static Future<Uint8List> fetchAllowlistedPhotoBytes(
    String url, {
    HttpClient? client,
    int maxRedirects = 5,
  }) async {
    if (!isAllowedProviderPhotoUrl(url)) {
      throw const SocketException('provider photo URL not allowlisted');
    }
    final owned = client == null;
    final http = client ?? HttpClient();
    try {
      var current = Uri.parse(url);
      for (var hop = 0; hop <= maxRedirects; hop += 1) {
        if (!isAllowedProviderPhotoUri(current)) {
          throw SocketException('unsafe provider photo redirect: $current');
        }
        final request = await http.getUrl(current);
        request.followRedirects = false;
        final response = await request.close();
        if (response.isRedirect ||
            response.statusCode == HttpStatus.movedPermanently ||
            response.statusCode == HttpStatus.movedTemporarily ||
            response.statusCode == HttpStatus.seeOther ||
            response.statusCode == HttpStatus.temporaryRedirect ||
            response.statusCode == HttpStatus.permanentRedirect) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          await response.drain<void>();
          if (location == null || location.isEmpty) {
            throw const SocketException('provider photo redirect missing Location');
          }
          final next = current.resolve(location);
          if (!isAllowedProviderPhotoUri(next)) {
            throw SocketException('unsafe provider photo redirect destination: $next');
          }
          current = next;
          continue;
        }
        if (response.statusCode != HttpStatus.ok) {
          await response.drain<void>();
          throw HttpException(
            'provider photo HTTP ${response.statusCode}',
            uri: current,
          );
        }
        final builder = BytesBuilder(copy: false);
        await for (final chunk in response) {
          builder.add(chunk);
          if (builder.length > 512 * 1024) {
            throw const SocketException('provider photo too large');
          }
        }
        return builder.takeBytes();
      }
      throw const SocketException('provider photo redirect limit exceeded');
    } finally {
      if (owned) {
        http.close(force: true);
      }
    }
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
              ? Image(
                  // Keyed by URL so a change/logout/switch never keeps a prior
                  // frame via gapless playback across accounts or blocked rows.
                  key: ValueKey<String>(url!),
                  image: _ProviderPhotoNetworkImage(url),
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

/// Network image that refuses off-allowlist HTTP redirect destinations.
final class _ProviderPhotoNetworkImage
    extends ImageProvider<_ProviderPhotoNetworkImage> {
  const _ProviderPhotoNetworkImage(this.url);

  final String url;

  @override
  Future<_ProviderPhotoNetworkImage> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_ProviderPhotoNetworkImage>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _ProviderPhotoNetworkImage key,
    ImageDecoderCallback decode,
  ) {
    final chunkEvents = StreamController<ImageChunkEvent>();
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode, chunkEvents),
      chunkEvents: chunkEvents.stream,
      scale: 1,
      debugLabel: url,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<String>('URL', url),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
    _ProviderPhotoNetworkImage key,
    ImageDecoderCallback decode,
    StreamController<ImageChunkEvent> chunkEvents,
  ) async {
    try {
      final bytes = await ProviderPhoto.fetchAllowlistedPhotoBytes(key.url);
      if (bytes.isEmpty) {
        throw StateError('Empty provider photo');
      }
      chunkEvents.add(
        ImageChunkEvent(
          cumulativeBytesLoaded: bytes.length,
          expectedTotalBytes: bytes.length,
        ),
      );
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } catch (_) {
      scheduleMicrotask(() {
        PaintingBinding.instance.imageCache.evict(key);
      });
      rethrow;
    } finally {
      unawaited(chunkEvents.close());
    }
  }

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) return false;
    return other is _ProviderPhotoNetworkImage && other.url == url;
  }

  @override
  int get hashCode => url.hashCode;
}
