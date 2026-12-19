import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../fridge/darkroom.dart';

class PickedPhoto {
  const PickedPhoto(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

class PhotoProblem implements Exception {
  const PhotoProblem(this.message);
  final String message;
}

/// Only phones have a camera the picker can open; a browser offers its own.
bool get hasCamera =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Null when the person changed their mind.
Future<PickedPhoto?> pickPhoto({bool camera = false}) async {
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1400,
      maxHeight: 1400,
      imageQuality: 84,
      requestFullMetadata: false,
    );
  } catch (_) {
    throw PhotoProblem(
      camera ? 'SIZ could not open the camera.' : 'SIZ could not open your photos.',
    );
  }
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  try {
    final image = await Darkroom.decode(bytes);
    final picked = PickedPhoto(bytes, image.width, image.height);
    image.dispose();
    return picked;
  } catch (_) {
    throw const PhotoProblem('SIZ cannot open that kind of picture. Try a JPEG or a PNG.');
  }
}
