import 'dart:io';
import 'dart:ui';

import 'package:berry_care_mobile/ai/diagnosis_detector.dart';
import 'package:berry_care_mobile/ai/finding_suggestion.dart';
import 'package:berry_care_mobile/ai/label_map.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loads and normalizes known disease labels', () async {
    final labels = await _loadLabels();

    expect(labels.resolve('Angular_Leafspot').nameId, 'Bercak Daun Bersudut');
    expect(labels.resolve('GRAY   MOLD').severity, 'action');
    expect(labels.resolve('Gray Mold').type, 'fruit');
    expect(labels.resolve('Gray Mold').recommendation, isNotEmpty);
  });

  test('unknown classes retain their names and use watch severity', () {
    final labels = LabelMap.fromJsonString(
      '{"leaf spot":{"name_id":"Spot",'
      '"type":"leaf","severity":"watch","recommendation":""}}',
    );

    final unknown = labels.resolve('Unknown_Class');

    expect(unknown.nameId, 'Unknown_Class');
    expect(unknown.type, isNull);
    expect(unknown.severity, 'watch');
  });

  test('maps top detection, highest severity, and field note', () async {
    final labels = await _loadLabels();
    final suggestion = FindingSuggestion.fromDetections(
      [
        const Detection(
          className: 'Leaf Spot',
          confidence: 0.54,
          box: Rect.fromLTRB(0.1, 0.2, 0.5, 0.6),
        ),
        const Detection(
          className: 'Gray Mold',
          confidence: 0.91,
          box: Rect.fromLTRB(0.2, 0.3, 0.8, 0.9),
        ),
      ],
      labels,
      fallbackType: 'leaf',
    );

    expect(suggestion.label, 'Kapang Kelabu (Botrytis)');
    expect(suggestion.type, 'fruit');
    expect(suggestion.severity, 'action');
    expect(suggestion.confidencePercent, closeTo(91, 0.001));
    expect(
      suggestion.notes,
      'Terdeteksi 1 indikasi Kapang Kelabu (Botrytis) dengan keyakinan tertinggi 91.0%; '
      '1 indikasi Bercak Daun dengan keyakinan tertinggi 54.0%.',
    );
  });

  test(
    'summarizes repeated detections by class and highest confidence',
    () async {
      final labels = await _loadLabels();
      final suggestion = FindingSuggestion.fromDetections(
        [
          const Detection(
            className: 'Powdery Mildew Fruit',
            confidence: 0.60,
            box: Rect.fromLTRB(0.1, 0.1, 0.3, 0.3),
          ),
          const Detection(
            className: 'Powdery Mildew Fruit',
            confidence: 0.763,
            box: Rect.fromLTRB(0.4, 0.4, 0.8, 0.8),
          ),
        ],
        labels,
        fallbackType: 'leaf',
      );

      expect(
        suggestion.notes,
        'Terdeteksi 2 indikasi Embun Tepung pada Buah dengan keyakinan tertinggi 76.3%.',
      );
    },
  );

  test('healthy choice has no model confidence and normal severity', () {
    final suggestion = FindingSuggestion.healthy(fallbackType: 'fruit');

    expect(suggestion.label, 'Sehat / Tidak Terdeteksi Penyakit');
    expect(suggestion.type, 'fruit');
    expect(suggestion.severity, 'ok');
    expect(suggestion.confidencePercent, isNull);
  });

  test(
    'serializes every detection with normalized box and percent confidence',
    () {
      final serialized = serializeDetections([
        const Detection(
          className: 'Leaf Spot',
          confidence: 0.54,
          box: Rect.fromLTRB(0.1, 0.2, 0.5, 0.6),
        ),
      ]);

      expect(serialized, [
        {
          'label': 'Leaf Spot',
          'confidence': 54.0,
          'box': [0.1, 0.2, 0.5, 0.6],
        },
      ]);
    },
  );
}

Future<LabelMap> _loadLabels() async => LabelMap.fromJsonString(
  await File('assets/models/label_map.json').readAsString(),
);
