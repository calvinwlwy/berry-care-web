import 'diagnosis_detector.dart';

Map<String, int> ripenessCountsFromDetections(List<Detection> detections) {
  final counts = <String, int>{};
  for (final detection in detections) {
    final label = detection.className.trim();
    if (label.isEmpty) continue;
    counts[label] = (counts[label] ?? 0) + 1;
  }
  return Map.unmodifiable(counts);
}
