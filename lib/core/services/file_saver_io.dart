import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

Future<void> saveBytes(Uint8List bytes, String fileName, String mimeType) async {
  await Share.shareXFiles(
    [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
    fileNameOverrides: [fileName],
    subject: fileName,
  );
}
