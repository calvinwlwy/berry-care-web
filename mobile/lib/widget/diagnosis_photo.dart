import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ai/diagnosis_detector.dart';
import '../ai/label_map.dart';
import '../helper/constant.dart';
import 'app_widgets.dart';

class DiagnosisPhoto extends StatefulWidget {
  const DiagnosisPhoto({
    required this.imageUrl,
    required this.detections,
    this.imageProvider,
    this.labels,
    super.key,
  });

  final String imageUrl;
  final List<Map<String, dynamic>>? detections;
  final ImageProvider<Object>? imageProvider;
  final Future<LabelMap>? labels;

  ImageProvider<Object> get _provider =>
      imageProvider ?? NetworkImage(imageUrl);

  @override
  State<DiagnosisPhoto> createState() => _DiagnosisPhotoState();
}

class _DiagnosisPhotoState extends State<DiagnosisPhoto> {
  late final Future<LabelMap> _labels;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;
  int _imageWidth = 0;
  int _imageHeight = 0;
  String? _resolvedUrl;

  @override
  void initState() {
    super.initState();
    _labels = widget.labels ?? LabelMap.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImageSize();
  }

  @override
  void didUpdateWidget(covariant DiagnosisPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _imageWidth = 0;
      _imageHeight = 0;
      _resolveImageSize();
    }
  }

  void _resolveImageSize() {
    if (_resolvedUrl == widget.imageUrl) return;
    _resolvedUrl = widget.imageUrl;
    final oldStream = _imageStream;
    final oldListener = _imageListener;
    if (oldStream != null && oldListener != null) {
      oldStream.removeListener(oldListener);
    }
    _imageListener = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() {
        _imageWidth = info.image.width;
        _imageHeight = info.image.height;
      });
    });
    _imageStream = widget._provider.resolve(
      createLocalImageConfiguration(context),
    )..addListener(_imageListener!);
  }

  @override
  void dispose() {
    final listener = _imageListener;
    if (listener != null) _imageStream?.removeListener(listener);
    super.dispose();
  }

  List<Detection> _validDetections() {
    final valid = <Detection>[];
    for (final item in widget.detections ?? const []) {
      final label = item['label'];
      final confidenceValue = item['confidence'];
      final boxValue = item['box'];
      if (label is! String || confidenceValue is! num || boxValue is! List) {
        continue;
      }
      if (boxValue.length != 4 || boxValue.any((value) => value is! num)) {
        continue;
      }
      final coordinates = boxValue
          .cast<num>()
          .map((value) => value.toDouble())
          .toList();
      if (coordinates.any(
        (value) => !value.isFinite || value < 0 || value > 1,
      )) {
        continue;
      }
      final box = Rect.fromLTRB(
        coordinates[0],
        coordinates[1],
        coordinates[2],
        coordinates[3],
      );
      if (box.width <= 0 || box.height <= 0) continue;
      final confidence = confidenceValue.toDouble();
      if (!confidence.isFinite || confidence < 0 || confidence > 100) continue;
      valid.add(
        Detection(className: label, confidence: confidence / 100, box: box),
      );
    }
    return valid;
  }

  @override
  Widget build(BuildContext context) {
    final detections = _validDetections();
    return ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: AspectRatio(
        aspectRatio: 1.15,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: widget._provider,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const EmptyPhoto(loading: true, message: 'Memuat foto...'),
            ),
            if (detections.isNotEmpty && _imageWidth > 0 && _imageHeight > 0)
              FutureBuilder<LabelMap>(
                future: _labels,
                builder: (context, snapshot) {
                  final labels = snapshot.data;
                  if (labels == null) return const SizedBox.shrink();
                  return CustomPaint(
                    key: const ValueKey('diagnosis-detection-overlay'),
                    painter: _DiagnosisBoxPainter(
                      imageWidth: _imageWidth,
                      imageHeight: _imageHeight,
                      detections: detections,
                      labels: labels,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _DiagnosisBoxPainter extends CustomPainter {
  const _DiagnosisBoxPainter({
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
    required this.labels,
  });

  final int imageWidth;
  final int imageHeight;
  final List<Detection> detections;
  final LabelMap labels;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / imageWidth, size.height / imageHeight);
    final imageSize = Size(imageWidth * scale, imageHeight * scale);
    final offset = Offset(
      (size.width - imageSize.width) / 2,
      (size.height - imageSize.height) / 2,
    );
    final outline = Paint()
      ..color = accentGreen
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final background = Paint()..color = darkGreen.withValues(alpha: 0.9);

    for (final detection in detections) {
      final box = Rect.fromLTRB(
        offset.dx + detection.box.left * imageSize.width,
        offset.dy + detection.box.top * imageSize.height,
        offset.dx + detection.box.right * imageSize.width,
        offset.dy + detection.box.bottom * imageSize.height,
      );
      canvas.drawRect(box, outline);
      final label = labels.resolve(detection.className).nameId;
      final text = TextPainter(
        text: TextSpan(
          text: '$label ${(detection.confidence * 100).toStringAsFixed(1)}%',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(0, size.width - 8));
      final position = Offset(
        box.left.clamp(0, math.max(0, size.width - text.width - 8)).toDouble(),
        math.max(0, box.top - text.height).toDouble(),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            position.dx,
            position.dy,
            text.width + 8,
            text.height + 4,
          ),
          const Radius.circular(3),
        ),
        background,
      );
      text.paint(canvas, position + const Offset(4, 2));
    }
  }

  @override
  bool shouldRepaint(covariant _DiagnosisBoxPainter oldDelegate) =>
      oldDelegate.detections != detections ||
      oldDelegate.imageWidth != imageWidth ||
      oldDelegate.imageHeight != imageHeight ||
      oldDelegate.labels != labels;
}
