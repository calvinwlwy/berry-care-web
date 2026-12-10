import 'package:flutter/material.dart';

import '../data/berry_care_models.dart';
import '../data/berry_care_service.dart';
import '../helper/constant.dart';
import '../widget/app_widgets.dart';
import '../widget/diagnosis_photo.dart';

class RipenessHistoryDetail extends StatelessWidget {
  const RipenessHistoryDetail({required this.scan, super.key});

  final RipenessScan scan;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: screenBackground,
    appBar: AppBar(
      backgroundColor: screenBackground,
      surfaceTintColor: Colors.transparent,
      title: const Text('Detail Kematangan'),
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
        if (scan.imageUrl != null && scan.imageUrl!.isNotEmpty)
          DiagnosisPhoto(
            imageUrl: resolveImageUri(scan.imageUrl).toString(),
            detections: scan.detections,
          )
        else
          const EmptyPhoto(message: 'Tidak ada foto pemindaian.'),
        const SizedBox(height: space16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ScanSourceBadge(isAiAssisted: scan.isAiAssisted),
              const SizedBox(height: space12),
              Text(
                scan.polybagCode ?? 'Pot tidak diketahui',
                style: const TextStyle(
                  color: inkColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              _DetailRow(
                label: 'Waktu',
                value: _formatDate(scan.scannedAt ?? scan.createdAt),
              ),
              const SizedBox(height: space16),
              const Text(
                'Jumlah per kelas',
                style: TextStyle(
                  color: inkColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              ...scan.counts.entries.map(
                (entry) =>
                    _DetailRow(label: entry.key, value: entry.value.toString()),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ScanSourceBadge extends StatelessWidget {
  const _ScanSourceBadge({required this.isAiAssisted});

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
      isAiAssisted ? 'Hasil AI (Disimpan Otomatis)' : 'Input Manual',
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
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: mutedColor, fontSize: 12),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: inkColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Waktu tidak tersedia';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
