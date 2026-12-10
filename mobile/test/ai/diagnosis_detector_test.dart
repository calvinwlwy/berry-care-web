import 'package:berry_care_mobile/ai/diagnosis_detector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('does not load the native model on unsupported platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    expect(await YoloDetector().isAvailable(), isFalse);
  });
}
