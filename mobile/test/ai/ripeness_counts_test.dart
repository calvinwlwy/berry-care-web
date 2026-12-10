import 'dart:ui' show Rect;

import 'package:berry_care_mobile/ai/diagnosis_detector.dart';
import 'package:berry_care_mobile/ai/ripeness_counts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('aggregates detections by their actual model class names', () {
    final counts = ripenessCountsFromDetections(const [
      Detection(
        className: 'Unripe',
        confidence: 0.8,
        box: Rect.fromLTRB(0.1, 0.1, 0.4, 0.4),
      ),
      Detection(
        className: 'Ripe',
        confidence: 0.9,
        box: Rect.fromLTRB(0.2, 0.2, 0.5, 0.5),
      ),
      Detection(
        className: 'Unripe',
        confidence: 0.7,
        box: Rect.fromLTRB(0.4, 0.4, 0.8, 0.8),
      ),
      Detection(
        className: ' ',
        confidence: 0.7,
        box: Rect.fromLTRB(0.4, 0.4, 0.8, 0.8),
      ),
    ]);

    expect(counts, {'Unripe': 2, 'Ripe': 1});
  });
}
