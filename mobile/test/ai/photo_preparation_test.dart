import 'dart:convert';
import 'dart:typed_data';

import 'package:berry_care_mobile/ai/photo_preparation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test(
    'normalizes orientation, limits dimensions, and encodes a small JPEG',
    () {
      final source = img.encodePng(img.Image(width: 2000, height: 1000));
      final prepared = preparePhotoBytes(Uint8List.fromList(source));
      final bytes = prepared['bytes']! as Uint8List;
      final decoded = img.decodeImage(bytes)!;

      expect(decoded.width, 1600);
      expect(decoded.height, 800);
      expect(bytes.length, lessThanOrEqualTo(5 * 1024 * 1024));
    },
  );

  test('rejects undecodable images', () {
    expect(
      () => preparePhotoBytes(base64Decode('aGVsbG8=')),
      throwsA(isA<FormatException>()),
    );
  });
}
