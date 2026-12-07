import 'dart:typed_data';

import 'file_export_stub.dart'
    if (dart.library.js_interop) 'file_export_web.dart';

class FileExportHelper {
  FileExportHelper._();

  static Future<void> exportPngFiles(
    List<(String filename, Uint8List bytes)> files,
  ) =>
      exportPngFilesImpl(files);
}
