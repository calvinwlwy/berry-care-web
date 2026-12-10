import 'diagnosis_detector.dart';
import 'label_map.dart';

class FindingSuggestion {
  const FindingSuggestion({
    required this.label,
    required this.type,
    required this.severity,
    required this.confidencePercent,
    required this.notes,
  });

  final String label;
  final String type;
  final String severity;
  final double? confidencePercent;
  final String? notes;

  static FindingSuggestion fromDetections(
    List<Detection> detections,
    LabelMap labels, {
    required String fallbackType,
  }) {
    if (detections.isEmpty) return noSymptoms(fallbackType: fallbackType);
    final sorted = [...detections]
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final leading = sorted.first;
    final leadingLabel = labels.resolve(leading.className);
    final highestSeverity = sorted
        .map((item) => labels.resolve(item.className).severity)
        .reduce(_higherSeverity);
    final grouped = <String, ({int count, double confidence})>{};
    for (final item in sorted) {
      final name = labels.resolve(item.className).nameId;
      final existing = grouped[name];
      grouped[name] = (
        count: (existing?.count ?? 0) + 1,
        confidence: existing == null || item.confidence > existing.confidence
            ? item.confidence
            : existing.confidence,
      );
    }
    final summary = grouped.entries
        .map(
          (entry) =>
              '${entry.value.count} indikasi ${entry.key} dengan '
              'keyakinan tertinggi '
              '${(entry.value.confidence * 100).toStringAsFixed(1)}%',
        )
        .join('; ');

    return FindingSuggestion(
      label: leadingLabel.nameId,
      type: leadingLabel.type ?? fallbackType,
      severity: highestSeverity,
      confidencePercent: leading.confidence * 100,
      notes: 'Terdeteksi $summary.',
    );
  }

  static FindingSuggestion healthy({required String fallbackType}) =>
      FindingSuggestion(
        label: 'Sehat / Tidak Terdeteksi Penyakit',
        type: fallbackType,
        severity: 'ok',
        confidencePercent: null,
        notes: 'Model tidak menemukan gejala di atas ambang. Ini bukan jaminan tanaman sehat.',
      );

  static FindingSuggestion noSymptoms({required String fallbackType}) =>
      healthy(fallbackType: fallbackType);

  static String _higherSeverity(String first, String second) {
    const rank = {'ok': 0, 'watch': 1, 'action': 2};
    return rank[first]! >= rank[second]! ? first : second;
  }
}

List<Map<String, Object>> serializeDetections(List<Detection> detections) =>
    detections
        .map((detection) => detection.toApiJson())
        .toList(growable: false);
