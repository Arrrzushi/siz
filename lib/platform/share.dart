import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import 'save_file.dart';

enum Shared { sent, saved, dropped, failed }

/// A laptop browser saves the picture; everything else has a share sheet.
bool get savesPictures =>
    kIsWeb &&
    defaultTargetPlatform != TargetPlatform.android &&
    defaultTargetPlatform != TargetPlatform.iOS;

Future<Shared> sharePicture(
  Uint8List png, {
  required String name,
  required String text,
  Rect? from,
}) async {
  if (savesPictures) {
    return saveFile(png, '$name.png') ? Shared.saved : Shared.failed;
  }
  return _share(
    ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png', name: '$name.png')],
      fileNameOverrides: ['$name.png'],
      text: text,
      sharePositionOrigin: from,
    ),
  );
}

Future<Shared> shareText(String text, {Rect? from}) => _share(
  ShareParams(text: text, sharePositionOrigin: from, mailToFallbackEnabled: false),
);

Future<Shared> _share(ShareParams params) async {
  try {
    final result = await SharePlus.instance.share(params);
    return result.status == ShareResultStatus.dismissed ? Shared.dropped : Shared.sent;
  } catch (_) {
    return Shared.failed;
  }
}
