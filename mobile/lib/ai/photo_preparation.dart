import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

Map<String, Object> preparePhotoBytes(Uint8List sourceBytes) {
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('Foto tidak dapat dibaca.');
  }
  final oriented = img.bakeOrientation(decoded);

  Uint8List encodeAtSize(int maxDimension, int quality) {
    final longestSide = math.max(oriented.width, oriented.height);
    final scale = math.min(1.0, maxDimension / longestSide);
    final width = math.max(1, (oriented.width * scale).round());
    final height = math.max(1, (oriented.height * scale).round());
    final resized = width == oriented.width && height == oriented.height
        ? oriented
        : img.copyResize(oriented, width: width, height: height);
    return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
  }

  var maxDimension = 1600;
  var quality = 85;
  var bytes = encodeAtSize(maxDimension, quality);
  while (bytes.length > 5 * 1024 * 1024 && quality > 45) {
    quality -= 10;
    bytes = encodeAtSize(maxDimension, quality);
  }
  while (bytes.length > 5 * 1024 * 1024 && maxDimension > 240) {
    maxDimension = (maxDimension * 0.8).round();
    quality = 70;
    bytes = encodeAtSize(maxDimension, quality);
  }
  if (bytes.length > 5 * 1024 * 1024) {
    throw const FormatException(
      'Foto terlalu besar untuk dikirim. Pilih foto yang lebih kecil.',
    );
  }

  final scale = math.min(
    1.0,
    maxDimension / math.max(oriented.width, oriented.height),
  );
  return {
    'bytes': bytes,
    'width': math.max(1, (oriented.width * scale).round()),
    'height': math.max(1, (oriented.height * scale).round()),
  };
}
