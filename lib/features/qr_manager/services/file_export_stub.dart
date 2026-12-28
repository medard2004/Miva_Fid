import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';

Future<void> exportPngFilesImpl(List<(String filename, Uint8List bytes)> files) async {
  final dir = await getTemporaryDirectory();
  final xFiles = <XFile>[];
  for (final (name, bytes) in files) {
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    xFiles.add(XFile(file.path, mimeType: 'image/png', name: name));
  }
  await Share.shareXFiles(xFiles, text: 'Affiche QR Code MivaFid (A5)');
}
