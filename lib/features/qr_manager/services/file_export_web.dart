import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

Future<void> exportPngFilesImpl(List<(String filename, Uint8List bytes)> files) async {
  final doc = globalContext['document'] as JSObject?;
  if (doc == null) return;

  for (final (name, bytes) in files) {
    final base64Str = base64Encode(bytes);
    final anchor = doc.callMethod('createElement'.toJS, 'a'.toJS) as JSObject?;
    if (anchor == null) continue;
    anchor['href'] = 'data:image/png;base64,$base64Str'.toJS;
    anchor['download'] = name.toJS;
    anchor.callMethod('click'.toJS);
  }
}
