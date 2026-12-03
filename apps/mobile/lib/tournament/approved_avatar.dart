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

  String _key(int epoch, String publicId, int revision, bool thumb) =>
      '$epoch|$publicId|$revision|${thumb ? 'thumb' : 'profile'}';

  Uint8List? read({
    required int epoch,
    required String publicId,
    required int revision,
    required bool thumb,
  }) => _bytes[_key(epoch, publicId, revision, thumb)];

  void store({
    required int epoch,
    required String publicId,
    required int revision,
    required bool thumb,
    required Uint8List bytes,
  }) {
    final key = _key(epoch, publicId, revision, thumb);
    if (!_bytes.containsKey(key) && _bytes.length >= maxEntries) {
      _bytes.remove(_bytes.keys.first);
    }
    _bytes[key] = bytes;
  }

  void invalidate(String publicId) {
    _bytes.removeWhere((key, _) => key.contains('|$publicId|'));
  }

  void clear() => _bytes.clear();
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
  });

  final UatApi api;
  final String? publicId;
  final int revision;
  final bool custom;
  final String fallbackKey;
  final int accountEpoch;
  final double size;
  final bool thumb;

  @override
  State<ApprovedAvatar> createState() => _ApprovedAvatarState();
}

final class _ApprovedAvatarState extends State<ApprovedAvatar> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ApprovedAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accountEpoch != widget.accountEpoch) {
      ApprovedAvatarCache.instance.clear();
      _bytes = null;
    }
    if (oldWidget.publicId != widget.publicId ||
        oldWidget.revision != widget.revision ||
        oldWidget.custom != widget.custom ||
        oldWidget.accountEpoch != widget.accountEpoch) {
      _load();
    }
  }

  Future<void> _load() async {
    final publicId = widget.publicId;
    if (!widget.custom || publicId == null || publicId.isEmpty) {
      if (mounted) setState(() => _bytes = null);
      return;
    }
    final cached = ApprovedAvatarCache.instance.read(
      epoch: widget.accountEpoch,
      publicId: publicId,
      revision: widget.revision,
      thumb: widget.thumb,
    );
    if (cached != null) {
      if (mounted) setState(() => _bytes = cached);
      return;
    }
    final epoch = widget.accountEpoch;
    final revision = widget.revision;
    final bytes = await widget.api.getJpeg(
      '/v1/players/$publicId/avatar${widget.thumb ? '?size=thumb' : ''}',
      maxBytes: widget.thumb ? 16384 : 81920,
    );
    if (!mounted || epoch != widget.accountEpoch || revision != widget.revision) {
      return;
    }
    if (bytes != null) {
      ApprovedAvatarCache.instance.store(
        epoch: epoch,
        publicId: publicId,
        revision: revision,
        thumb: widget.thumb,
        bytes: bytes,
      );
    }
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
