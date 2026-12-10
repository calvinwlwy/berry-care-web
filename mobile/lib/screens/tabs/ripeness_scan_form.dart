import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../ai/diagnosis_detector.dart';
import '../../ai/ripeness_counts.dart';
import '../../data/berry_care_models.dart';
import '../../data/berry_care_service.dart';
import '../../helper/constant.dart';
import '../../widget/app_widgets.dart';

class RipenessScanForm extends StatefulWidget {
  const RipenessScanForm({
    required this.service,
    required this.polybag,
    required this.photo,
    required this.photoBytes,
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
    required this.onSaved,
    this.modelName,
    super.key,
  });

  final BerryCareService service;
  final Polybag polybag;
  final XFile photo;
  final Uint8List photoBytes;
  final int imageWidth;
  final int imageHeight;
  final List<Detection>? detections;
  final String? modelName;
  final ValueChanged<RipenessScan> onSaved;

  @override
  State<RipenessScanForm> createState() => _RipenessScanFormState();
}

class _RipenessScanFormState extends State<RipenessScanForm> {
  final _formKey = GlobalKey<FormState>();
  final List<_RipenessCountEntry> _entries = [];
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.modelName != null) return;
    final detectedCounts = ripenessCountsFromDetections(
      widget.detections ?? const [],
    );
    if (detectedCounts.isEmpty) {
      _entries.add(_RipenessCountEntry());
    } else {
      for (final entry in detectedCounts.entries) {
        _entries.add(
          _RipenessCountEntry(label: entry.key, count: entry.value.toString()),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.dispose();
    }
    super.dispose();
  }

  void _addEntry() {
    if (_entries.length >= 20) return;
    setState(() => _entries.add(_RipenessCountEntry()));
  }

  void _removeEntry(_RipenessCountEntry entry) {
    setState(() => _entries.remove(entry));
    entry.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final aiAssisted = widget.modelName != null;
    if (!aiAssisted && !_formKey.currentState!.validate()) return;

    final counts = aiAssisted
        ? ripenessCountsFromDetections(widget.detections ?? const [])
        : <String, int>{};
    if (!aiAssisted) {
      for (final entry in _entries) {
        final label = entry.label.text.trim();
        if (label.isEmpty) continue;
        counts[label] =
            (counts[label] ?? 0) + int.parse(entry.count.text.trim());
      }
    }
    if (counts.isEmpty && !aiAssisted) {
      setState(() => _error = 'Tambahkan minimal satu kelas kematangan.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final scan = await widget.service.createRipenessScan(
        polybagId: widget.polybag.id,
        counts: counts,
        scannedAt: DateTime.now().toUtc(),
        image: widget.photo,
        detections: widget.detections
            ?.map((detection) => detection.toApiJson())
            .toList(),
        modelName: widget.modelName,
      );
      if (!mounted) return;
      widget.onSaved(scan);
      Navigator.of(context).pop(scan);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            error.errors.values.expand((messages) => messages).firstOrNull ??
            error.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final aiAssisted = widget.modelName != null;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        pagePadding,
        space8,
        pagePadding,
        MediaQuery.viewInsetsOf(context).bottom + space24,
      ),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tinjau Kematangan',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: _saving ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        Text(
          aiAssisted
              ? 'Periksa hasil model sebelum disimpan.'
              : 'Periksa atau ubah jumlah kelas sebelum disimpan.',
          style: TextStyle(color: mutedColor, fontSize: 12),
        ),
        const SizedBox(height: space12),
        ClipRRect(
          borderRadius: BorderRadius.circular(cardRadius),
          child: SizedBox(
            height: 190,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(
                  widget.photoBytes,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
                ),
                if (widget.detections?.isNotEmpty == true)
                  CustomPaint(
                    painter: _RipenessDetectionPainter(
                      imageWidth: widget.imageWidth,
                      imageHeight: widget.imageHeight,
                      detections: widget.detections!,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: space8),
        Text(
          '${widget.polybag.code} • Blok ${widget.polybag.block}',
          style: const TextStyle(color: mutedColor, fontSize: 12),
        ),
        if (!aiAssisted) ...[
          const SizedBox(height: space12),
          const _ManualModeNotice(),
        ] else ...[
          const SizedBox(height: space12),
          const _ManualModeNotice(
            message: 'Hasil model AI. Periksa kembali sebelum disimpan.',
          ),
        ],
        const SizedBox(height: space16),
        if (widget.detections?.isNotEmpty == true) ...[
          const Text(
            'Saran model',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: space8),
          ...widget.detections!.map(
            (detection) => Padding(
              padding: const EdgeInsets.only(bottom: space4),
              child: Text(
                '${detection.className} • ${(detection.confidence * 100).toStringAsFixed(1)}%',
                style: const TextStyle(color: mutedColor, fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: space12),
        ],
        if (aiAssisted && widget.detections?.isEmpty == true)
          const Padding(
            padding: EdgeInsets.only(bottom: space12),
            child: Text(
              'Model tidak menemukan objek kematangan di atas ambang. '
              'Ini bukan kepastian bahwa buah belum matang.',
              style: TextStyle(color: mutedColor, fontSize: 12, height: 1.5),
            ),
          ),
        if (!aiAssisted) ...[
          const Text(
            'Jumlah per kelas',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: space8),
          Form(
            key: _formKey,
            child: Column(
              children: [
                for (final entry in _entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: space8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: entry.label,
                            maxLength: 100,
                            decoration: const InputDecoration(
                              labelText: 'Nama kelas',
                              counterText: '',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Nama kelas wajib diisi.'
                                : null,
                          ),
                        ),
                        const SizedBox(width: space8),
                        Expanded(
                          child: TextFormField(
                            controller: entry.count,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Jumlah',
                            ),
                            validator: (value) {
                              final count = int.tryParse(value?.trim() ?? '');
                              return count == null || count < 0
                                  ? 'Jumlah tidak valid.'
                                  : null;
                            },
                          ),
                        ),
                        if (_entries.length > 1)
                          IconButton(
                            tooltip: 'Hapus kelas',
                            onPressed: _saving
                                ? null
                                : () => _removeEntry(entry),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving || _entries.length >= 20 ? null : _addEntry,
              icon: const Icon(Icons.add),
              label: const Text('Tambah kelas'),
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: space8),
          Text(
            _error!,
            style: const TextStyle(color: dangerColor, fontSize: 12),
          ),
        ],
        const SizedBox(height: space12),
        AppButton(
          label: _saving ? 'Menyimpan...' : 'Simpan Estimasi',
          icon: Icons.cloud_upload_outlined,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}

class _RipenessCountEntry {
  _RipenessCountEntry({String label = '', String count = '0'})
    : label = TextEditingController(text: label),
      count = TextEditingController(text: count);

  final TextEditingController label;
  final TextEditingController count;

  void dispose() {
    label.dispose();
    count.dispose();
  }
}

class _ManualModeNotice extends StatelessWidget {
  const _ManualModeNotice({
    this.message = 'Model kematangan belum tersedia. Isi jumlah secara manual.',
  });

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(space12),
    decoration: BoxDecoration(
      color: paleGreen,
      borderRadius: BorderRadius.circular(smallRadius),
      border: Border.all(color: lightGreen),
    ),
    child: Text(
      message,
      style: const TextStyle(color: darkGreen, fontSize: 12),
    ),
  );
}

class _RipenessDetectionPainter extends CustomPainter {
  const _RipenessDetectionPainter({
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
  });

  final int imageWidth;
  final int imageHeight;
  final List<Detection> detections;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageWidth <= 0 || imageHeight <= 0) return;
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
      final text = TextPainter(
        text: TextSpan(
          text:
              '${detection.className} ${(detection.confidence * 100).toStringAsFixed(0)}%',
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
  bool shouldRepaint(covariant _RipenessDetectionPainter oldDelegate) =>
      oldDelegate.detections != detections ||
      oldDelegate.imageWidth != imageWidth ||
      oldDelegate.imageHeight != imageHeight;
}
