import 'dart:typed_data';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

Uint8List resizeJpegForUpload(Uint8List photoBytes) {
  final decoded = img.decodeImage(photoBytes);
  if (decoded == null) {
    throw const FormatException('Foto dari kamera tidak dapat dibaca.');
  }

  final oriented = img.bakeOrientation(decoded);
  const maxDimension = 1024;
  final scale = math.min(
    1.0,
    maxDimension / math.max(oriented.width, oriented.height),
  );
  final resized = scale == 1
      ? oriented
      : img.copyResize(
          oriented,
          width: (oriented.width * scale).round(),
          height: (oriented.height * scale).round(),
          interpolation: img.Interpolation.average,
        );

  return Uint8List.fromList(img.encodeJpg(resized, quality: 65));
}

Uint8List compressJpegForUpload(
  Uint8List photoBytes, {
  int maxBytes = 600 * 1024,
}) {
  final decoded = img.decodeImage(photoBytes);
  if (decoded == null) {
    throw const FormatException('Foto dari kamera tidak dapat dibaca.');
  }

  final oriented = img.bakeOrientation(decoded);
  const maxDimension = 1600;
  const minDimension = 720;
  final initialScale = math.min(
    1.0,
    maxDimension / math.max(oriented.width, oriented.height),
  );
  var resized = initialScale == 1
      ? oriented
      : img.copyResize(
          oriented,
          width: (oriented.width * initialScale).round(),
          height: (oriented.height * initialScale).round(),
          interpolation: img.Interpolation.average,
        );

  while (true) {
    for (final quality in [85, 75, 65, 55, 45, 35]) {
      final jpeg = Uint8List.fromList(img.encodeJpg(resized, quality: quality));
      if (jpeg.lengthInBytes <= maxBytes) return jpeg;
    }

    final currentMaxDimension = math.max(resized.width, resized.height);
    if (currentMaxDimension <= minDimension) {
      throw StateError(
        'Foto masih melebihi ${(maxBytes / 1024).round()} KB setelah dikompres. '
        'Ambil ulang foto dengan pencahayaan yang cukup.',
      );
    }

    final nextMaxDimension = math.max(
      minDimension,
      (currentMaxDimension * 0.85).round(),
    );
    final scale = nextMaxDimension / currentMaxDimension;
    resized = img.copyResize(
      resized,
      width: (resized.width * scale).round(),
      height: (resized.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }
}
