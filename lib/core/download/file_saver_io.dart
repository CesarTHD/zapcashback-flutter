import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Grava o arquivo na pasta de documentos do aplicativo e devolve o caminho.
Future<String?> saveBytes(Uint8List bytes, String filename, String mimeType) async {
  final directory = await getApplicationDocumentsDirectory();
  final file = File('${directory.path}${Platform.pathSeparator}$filename');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
