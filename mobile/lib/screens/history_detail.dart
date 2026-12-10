import 'package:flutter/material.dart';

import '../data/berry_care_models.dart';
import '../data/berry_care_service.dart';
import '../helper/constant.dart';
import '../widget/app_widgets.dart';
import '../widget/diagnosis_photo.dart';

class HistoryDetail extends StatelessWidget {
  const HistoryDetail({required this.diagnosis, super.key});

  final Diagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final imageUrl = diagnosis.imageUrl ?? diagnosis.imagePath;
    final recordedAt = diagnosis.scannedAt ?? diagnosis.createdAt;

    return Scaffold(
      backgroundColor: screenBackground,
      appBar: AppBar(
        backgroundColor: screenBackground,
        surfaceTintColor: Colors.transparent,
        title: const Text('Detail Temuan'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Kembali',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          pagePadding,
          space8,
          pagePadding,
          space24,
        ),
        children: [
          imageUrl == null || imageUrl.isEmpty
              ? const EmptyPhoto(message: 'Tidak ada foto diagnosis.')
              : DiagnosisPhoto(
                  imageUrl: resolveImageUri(imageUrl).toString(),
                  detections: diagnosis.detections,
                ),
          const SizedBox(height: space16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SourceBadge(isAiAssisted: diagnosis.isAiAssisted),
                const SizedBox(height: space12),
                Text(
                  diagnosis.label,
                  style: const TextStyle(
                    color: inkColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: space12),
                _DetailRow(label: 'Jenis', value: _typeLabel(diagnosis.type)),
                _DetailRow(
                  label: 'Tingkat',
                  value: _severityLabel(diagnosis.severity),
                ),
                _DetailRow(
                  label: 'Pot',
                  value: diagnosis.polybagCode ?? 'Tidak diketahui',
                ),
                _DetailRow(
                  label: 'Kategori',
                  value: diagnosis.categoryLabel?.trim().isNotEmpty == true
                      ? diagnosis.categoryLabel!
                      : 'Bagian tanaman: ${_typeLabel(diagnosis.type)}',
                ),
                _DetailRow(
                  label: 'Waktu',
                  value: recordedAt == null
                      ? 'Tidak tersedia'
                      : _formatDate(recordedAt),
                ),
                if (diagnosis.confidence != null)
                  _DetailRow(
                    label: 'Akurasi',
                    value: '${diagnosis.confidence!.toStringAsFixed(1)}%',
                  ),
                if (diagnosis.notes?.trim().isNotEmpty == true)
                  _DetailRow(label: 'Catatan', value: diagnosis.notes!.trim()),
                if (diagnosis.recommendation?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: space16),
                  const Text(
                    'Rekomendasi Tindakan Awal',
                    style: TextStyle(
                      color: inkColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: space4),
                  Text(
                    diagnosis.recommendation!,
                    style: const TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: space4),
                  const Text(
                    'Saran awal saja; konfirmasikan dengan agronom sebelum tindakan lanjutan.',
                    style: TextStyle(color: mutedColor, fontSize: 10),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.isAiAssisted});

  final bool isAiAssisted;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: space8, vertical: space4),
    decoration: BoxDecoration(
      color: isAiAssisted ? paleGreen : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(smallRadius),
      border: Border.all(color: isAiAssisted ? lightGreen : borderColor),
    ),
    child: Text(
      isAiAssisted ? 'Saran AI (Disimpan Pengguna)' : 'Input Manual',
      style: TextStyle(
        color: isAiAssisted ? darkGreen : mutedColor,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: space12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: const TextStyle(color: mutedColor, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: inkColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

String _typeLabel(String type) => switch (type) {
  'leaf' => 'Daun',
  'fruit' => 'Buah',
  _ => type,
};

String _severityLabel(String severity) => switch (severity) {
  'ok' => 'Normal',
  'watch' => 'Perlu dipantau',
  'action' => 'Perlu tindakan',
  _ => severity,
};

String _formatDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
