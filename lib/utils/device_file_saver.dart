import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

Future<void> saveDeviceFile({
  required String name,
  required Uint8List bytes,
  required String fileExtension,
  required MimeType mimeType,
  String subfolder = 'HRMS',
}) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    // iOS has no shared Downloads directory; saveFile stores in the app's
    // Documents directory, which is exposed in the Files app via Info.plist.
    await FileSaver.instance.saveFile(
      name: name,
      bytes: bytes,
      fileExtension: fileExtension,
      mimeType: mimeType,
    );
    return;
  }

  await FileSaver.instance.saveToDownloads(
    name: name,
    bytes: bytes,
    fileExtension: fileExtension,
    mimeType: mimeType,
    subfolder: subfolder,
  );
}

String savedPdfSuccessMessage() {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    return 'PDF tersimpan di aplikasi Files (HRMS Mobile).';
  }
  return 'PDF tersimpan di Downloads/HRMS.';
}
