import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/bundled_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

/// Revision-scoped JPEG cache. Cleared on account change and on block.
final class ApprovedAvatarCache {
  ApprovedAvatarCache._();

  static final instance = ApprovedAvatarCache._();
  static const maxEntries = 48;
  final Map<String, Uint8List> _bytes = {};
  var generation = 0;

  String _key(
    int epoch,
    String origin,
    String publicId,
    int revision,
    bool thumb,
  ) =>
      '$epoch|$origin|$publicId|$revision|${thumb ? 'thumb' : 'profile'}';

  Uint8List? read({
    required int epoch,
    required String origin,
    required String publicId,
    required int revision,
    required bool thumb,
  }) => _bytes[_key(epoch, origin, publicId, revision, thumb)];

  void store({
    required int generation,
    required int epoch,
    required String origin,
    required String publicId,
    required int revision,
    required bool thumb,
    required Uint8List bytes,
  }) {
    if (generation != this.generation) return;
    final key = _key(epoch, origin, publicId, revision, thumb);
    if (!_bytes.containsKey(key) && _bytes.length >= maxEntries) {
      _bytes.remove(_bytes.keys.first);
    }
    _bytes[key] = bytes;
  }

  void invalidate(String publicId) {
    generation++;
    _bytes.removeWhere((key, _) => key.contains('|$publicId|'));
  }

  void clear() {
    generation++;
    _bytes.clear();
  }
}

/// Approved custom photo, or the bundled mark when the photo is unavailable.
final class ApprovedAvatar extends StatefulWidget {
  const ApprovedAvatar({
    super.key,
    required this.api,
    required this.publicId,
    required this.revision,
    required this.custom,
    required this.fallbackKey,
    required this.accountEpoch,
    this.size = 40,
    this.thumb = false,
    this.loadJpeg,
  });

  final UatApi api;
  final String? publicId;
  final int revision;
  final bool custom;
  final String fallbackKey;
  final int accountEpoch;
  final double size;
  final bool thumb;

  /// Test seam. Production loads through [api].
  final Future<Uint8List?> Function(String path, {required int maxBytes})?
  loadJpeg;

  @override
  State<ApprovedAvatar> createState() => _ApprovedAvatarState();
}

final class _ApprovedAvatarState extends State<ApprovedAvatar> {
  Uint8List? _bytes;
  var _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ApprovedAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final identityChanged =
        oldWidget.publicId != widget.publicId ||
        oldWidget.revision != widget.revision ||
        oldWidget.custom != widget.custom ||
        oldWidget.accountEpoch != widget.accountEpoch ||
        oldWidget.api.baseUrl != widget.api.baseUrl ||
        oldWidget.thumb != widget.thumb;
    if (oldWidget.accountEpoch != widget.accountEpoch) {
      ApprovedAvatarCache.instance.clear();
    }
    if (!identityChanged) return;
    _bytes = null;
    _load();
  }

  bool _owns({
    required int request,
    required int generation,
    required String? publicId,
    required int revision,
    required int epoch,
    required bool custom,
    required String origin,
    required bool thumb,
  }) {
    return mounted &&
        request == _request &&
        generation == ApprovedAvatarCache.instance.generation &&
        publicId == widget.publicId &&
        revision == widget.revision &&
        epoch == widget.accountEpoch &&
        custom == widget.custom &&
        origin == widget.api.baseUrl &&
        thumb == widget.thumb;
  }

  Future<void> _load() async {
    final request = ++_request;
    final publicId = widget.publicId;
    final revision = widget.revision;
    final epoch = widget.accountEpoch;
    final custom = widget.custom;
    final origin = widget.api.baseUrl;
    final thumb = widget.thumb;
    final generation = ApprovedAvatarCache.instance.generation;
    bool current() => _owns(
      request: request,
      generation: generation,
      publicId: publicId,
      revision: revision,
      epoch: epoch,
      custom: custom,
      origin: origin,
      thumb: thumb,
    );
    if (!custom || publicId == null || publicId.isEmpty) {
      if (current()) setState(() => _bytes = null);
      return;
    }
    final cached = ApprovedAvatarCache.instance.read(
      epoch: epoch,
      origin: origin,
      publicId: publicId,
      revision: revision,
      thumb: thumb,
    );
    if (cached != null) {
      if (current()) setState(() => _bytes = cached);
      return;
    }
    final path = '/v1/players/$publicId/avatar${thumb ? '?size=thumb' : ''}';
    final maxBytes = thumb ? 16384 : 81920;
    final bytes = widget.loadJpeg == null
        ? await widget.api.getJpeg(path, maxBytes: maxBytes)
        : await widget.loadJpeg!(path, maxBytes: maxBytes);
    if (!current()) return;
    if (bytes != null) {
      ApprovedAvatarCache.instance.store(
        generation: generation,
        epoch: epoch,
        origin: origin,
        publicId: publicId,
        revision: revision,
        thumb: thumb,
        bytes: bytes,
      );
    }
    if (!current()) return;
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (!widget.custom || bytes == null) {
      return BundledAvatar(avatarKey: widget.fallbackKey, size: widget.size);
    }
    return ClipOval(
      child: Image.memory(
        bytes,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            BundledAvatar(avatarKey: widget.fallbackKey, size: widget.size),
      ),
    );
  }
}
