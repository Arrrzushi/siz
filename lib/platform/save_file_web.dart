import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Puts a PNG in the browser's downloads.
bool saveFile(Uint8List bytes, String name) {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  (web.document.createElement('a') as web.HTMLAnchorElement)
    ..href = url
    ..download = name
    ..click();
  web.URL.revokeObjectURL(url);
  return true;
}
