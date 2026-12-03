import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// Square JPEG preview produced on device. The server re-encodes again.
abstract class PublicAvatarPicker {
  Future<Uint8List?> pickSquareJpeg();
}

final class CallbackAvatarPicker implements PublicAvatarPicker {
  const CallbackAvatarPicker(this.callback);

  final Future<List<int>?> Function()? callback;

  @override
  Future<Uint8List?> pickSquareJpeg() async {
    final bytes = await callback?.call();
    if (bytes == null || bytes.isEmpty) return null;
    return Uint8List.fromList(bytes);
  }
}

final class ImagePickerPublicAvatar implements PublicAvatarPicker {
  ImagePickerPublicAvatar({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<Uint8List?> pickSquareJpeg() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    final raw = await file.readAsBytes();
    if (raw.length > 5 * 1024 * 1024) return null;
    final decoded = img.decodeImage(raw);
    if (decoded == null) return null;
    final side = decoded.width < decoded.height ? decoded.width : decoded.height;
    final cropped = img.copyCrop(
      decoded,
      x: (decoded.width - side) ~/ 2,
      y: (decoded.height - side) ~/ 2,
      width: side,
      height: side,
    );
    final square = img.copyResize(cropped, width: 256, height: 256);
    return Uint8List.fromList(img.encodeJpg(square, quality: 80));
  }
}
