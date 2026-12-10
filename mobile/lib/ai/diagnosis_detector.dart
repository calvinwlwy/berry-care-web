import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ultralytics_yolo/yolo.dart';

import '../helper/constant.dart';

class Detection {
  const Detection({
    required this.className,
    required this.confidence,
    required this.box,
  });

  final String className;
  final double confidence;
  final Rect box;

  Map<String, Object> toApiJson() => {
    'label': className,
    'confidence': confidence * 100,
    'box': [box.left, box.top, box.right, box.bottom],
  };
}

abstract interface class DiagnosisDetector {
  Future<bool> isAvailable();

  Future<List<Detection>> detect(Uint8List imageBytes);
}

class YoloDetector implements DiagnosisDetector {
  YoloDetector({
    AssetBundle? bundle,
    this.modelPath = scanModelAsset,
    this.confidenceThreshold = scanConfidenceThreshold,
    this.iouThreshold = scanIouThreshold,
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String modelPath;
  final double confidenceThreshold;
  final double iouThreshold;
  YOLO? _yolo;
  Future<bool>? _availability;

  @override
  Future<bool> isAvailable() {
    if (kIsWeb ||
        !{
          TargetPlatform.android,
          TargetPlatform.iOS,
        }.contains(defaultTargetPlatform)) {
      return Future.value(false);
    }
    return _availability ??= _loadModel();
  }

  Future<bool> _loadModel() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(_bundle);
      if (!manifest.listAssets().contains(modelPath)) return false;

      final yolo = YOLO(
        modelPath: modelPath,
        task: YOLOTask.detect,
        useMultiInstance: true,
        numItemsThreshold: 20,
      );
      if (!await yolo.loadModel()) return false;
      _yolo = yolo;
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<List<Detection>> detect(Uint8List imageBytes) async {
    if (!await isAvailable() || _yolo == null) {
      throw StateError('Model deteksi tidak tersedia.');
    }
    final response = await _yolo!.predict(
      imageBytes,
      confidenceThreshold: confidenceThreshold,
      iouThreshold: iouThreshold,
    );
    final values = response['detections'];
    if (values is! List) {
      throw const FormatException('Respons deteksi model tidak valid.');
    }

    final detections = <Detection>[];
    for (final value in values) {
      if (value is! Map) {
        throw const FormatException('Item deteksi model tidak valid.');
      }
      final result = YOLOResult.fromMap(Map<dynamic, dynamic>.from(value));
      final rect = result.normalizedBox;
      if (!result.confidence.isFinite ||
          !rect.left.isFinite ||
          !rect.top.isFinite ||
          !rect.right.isFinite ||
          !rect.bottom.isFinite) {
        continue;
      }
      final box = Rect.fromLTRB(
        rect.left.clamp(0, 1).toDouble(),
        rect.top.clamp(0, 1).toDouble(),
        rect.right.clamp(0, 1).toDouble(),
        rect.bottom.clamp(0, 1).toDouble(),
      );
      if (result.confidence < confidenceThreshold ||
          box.width <= 0 ||
          box.height <= 0) {
        continue;
      }
      detections.add(
        Detection(
          className: result.className,
          confidence: result.confidence.clamp(0, 1).toDouble(),
          box: box,
        ),
      );
    }
    detections.sort((a, b) => b.confidence.compareTo(a.confidence));
    return detections;
  }
}
