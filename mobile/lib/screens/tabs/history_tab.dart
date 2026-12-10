import 'package:flutter/material.dart';

import '../../data/berry_care_models.dart';
import '../../data/berry_care_service.dart';
import '../../helper/constant.dart';
import '../../screens/history_detail.dart';
import '../../screens/ripeness_history_detail.dart';
import '../../widget/app_widgets.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({
    required this.service,
    required this.refreshSignal,
    super.key,
  });

  final BerryCareService service;
  final ValueNotifier<int> refreshSignal;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  String _filter = '';
  bool _ripenessMode = false;
  ApiPage<Diagnosis>? _page;
  ApiPage<RipenessScan>? _ripenessPage;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_onRefreshSignal);
    _load();
  }

  @override
  void didUpdateWidget(covariant HistoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      oldWidget.refreshSignal.removeListener(_onRefreshSignal);
      widget.refreshSignal.addListener(_onRefreshSignal);
    }
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_onRefreshSignal);
    super.dispose();
  }

  void _onRefreshSignal() => _load();

  Future<void> _load({int page = 1}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_ripenessMode) {
        final result = await widget.service.fetchRipenessScans(
          page: page,
          perPage: 15,
        );
        if (!mounted) return;
        setState(() {
          _ripenessPage = result;
          _loading = false;
        });
        return;
      }
      final result = await widget.service.fetchDiagnoses(
        page: page,
        type: _filter.isEmpty ? null : _filter,
        perPage: 15,
      );
      if (!mounted) return;
      setState(() {
        _page = result;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final diagnoses = _page?.items ?? const <Diagnosis>[];
    final ripenessScans = _ripenessPage?.items ?? const <RipenessScan>[];
    return RefreshIndicator(
      onRefresh: _load,
      color: primaryColor,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          pagePadding,
          space16,
          pagePadding,
          space24,
        ),
        children: [
          const ScreenHeader(
            title: 'Riwayat Pemindaian',
            eyebrow: 'TEMUAN LAPANGAN',
          ),
          Row(
            children: [
              _modeChip('Penyakit', false),
              const SizedBox(width: space8),
              _modeChip('Kematangan', true),
            ],
          ),
          const SizedBox(height: space8),
          if (!_ripenessMode)
            Row(
              children: [
                _filterChip('Semua', ''),
                const SizedBox(width: space8),
                _filterChip('Daun', 'leaf'),
                const SizedBox(width: space8),
                _filterChip('Buah', 'fruit'),
              ],
            ),
          const SizedBox(height: space12),
          if (_loading &&
              (_ripenessMode ? _ripenessPage == null : _page == null))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: space24),
              child: Center(
                child: CircularProgressIndicator(color: primaryColor),
              ),
            )
          else if (_error != null &&
              (_ripenessMode ? _ripenessPage == null : _page == null))
            _HistoryError(message: _error!, onRetry: _load)
          else if (_ripenessMode && ripenessScans.isEmpty)
            const AppCard(
              padding: EdgeInsets.symmetric(
                vertical: space24,
                horizontal: space16,
              ),
              child: Column(
                children: [
                  Icon(Icons.grass_outlined, color: subtleColor, size: 32),
                  SizedBox(height: space8),
                  Text(
                    'Belum ada pemindaian kematangan.',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  SizedBox(height: space4),
                  Text(
                    'Pemindaian yang disimpan akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: mutedColor, fontSize: 11),
                  ),
                ],
              ),
            )
          else if (_ripenessMode) ...[
            Text(
              '${_ripenessPage?.total ?? ripenessScans.length} PEMINDAIAN TERSIMPAN',
              style: const TextStyle(
                color: mutedColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: space8),
            ...ripenessScans.map(
              (scan) => Padding(
                padding: const EdgeInsets.only(bottom: space12),
                child: InkWell(
                  key: ValueKey('ripeness-scan-${scan.id}'),
                  borderRadius: BorderRadius.circular(cardRadius),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RipenessHistoryDetail(scan: scan),
                    ),
                  ),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(cardRadius),
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            height: 150,
                            child: scan.imageUrl == null
                                ? const EmptyPhoto(
                                    message: 'Tidak ada foto pemindaian.',
                                  )
                                : _RipenessPhoto(url: scan.imageUrl!),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(space12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scan.polybagCode ?? 'Pot tidak diketahui',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: space4),
                              Text(
                                _countsLabel(scan.counts),
                                style: const TextStyle(
                                  color: mutedColor,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: space4),
                              Text(
                                _formatDate(scan.scannedAt),
                                style: const TextStyle(
                                  color: mutedColor,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _pagination(
              currentPage: _ripenessPage!.currentPage,
              lastPage: _ripenessPage!.lastPage,
              hasNextPage: _ripenessPage!.hasNextPage,
            ),
          ] else if (diagnoses.isEmpty)
            const AppCard(
              padding: EdgeInsets.symmetric(
                vertical: space24,
                horizontal: space16,
              ),
              child: Column(
                children: [
                  Icon(Icons.history, color: subtleColor, size: 32),
                  SizedBox(height: space8),
                  Text(
                    'Belum ada riwayat diagnosis.',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  SizedBox(height: space4),
                  Text(
                    'Temuan yang disimpan akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: mutedColor, fontSize: 11),
                  ),
                ],
              ),
            )
          else ...[
            Text(
              '${_page?.total ?? diagnoses.length} TEMUAN TERSIMPAN',
              style: const TextStyle(
                color: mutedColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: space8),
            ...diagnoses.map(
              (diagnosis) => Padding(
                padding: const EdgeInsets.only(bottom: space12),
                child: InkWell(
                  key: ValueKey('diagnosis-${diagnosis.id}'),
                  borderRadius: BorderRadius.circular(cardRadius),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HistoryDetail(diagnosis: diagnosis),
                    ),
                  ),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(cardRadius),
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            height: 150,
                            child: _DiagnosisPhoto(url: _imageUrl(diagnosis)),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(space12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      diagnosis.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: space4),
                                    Text(
                                      '${_typeLabel(diagnosis.type)} • ${diagnosis.polybagCode ?? 'Tanpa pot'}',
                                      style: const TextStyle(
                                        color: mutedColor,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: space4),
                                    Text(
                                      '${_severityLabel(diagnosis.severity)} • ${_formatDate(diagnosis.scannedAt)}',
                                      style: const TextStyle(
                                        color: mutedColor,
                                        fontSize: 10,
                                      ),
                                    ),
                                    if (diagnosis.confidence != null)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: space4,
                                        ),
                                        child: Text(
                                          'Akurasi ${diagnosis.confidence!.toStringAsFixed(1)}%',
                                          style: const TextStyle(
                                            color: primaryColor,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: subtleColor,
                                size: 19,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _pagination(
              currentPage: _page!.currentPage,
              lastPage: _page!.lastPage,
              hasNextPage: _page!.hasNextPage,
            ),
          ],
        ],
      ),
    );
  }

  Widget _filterChip(String label, String type) => AppChip(
    label: label,
    selected: _filter == type,
    onSelected: (_) {
      setState(() => _filter = type);
      _load();
    },
  );

  Widget _modeChip(String label, bool ripeness) => AppChip(
    label: label,
    selected: _ripenessMode == ripeness,
    onSelected: (_) {
      setState(() {
        _ripenessMode = ripeness;
        _error = null;
        _loading = true;
      });
      _load();
    },
  );

  Widget _pagination({
    required int currentPage,
    required int lastPage,
    required bool hasNextPage,
  }) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        'Halaman $currentPage dari $lastPage',
        style: const TextStyle(color: mutedColor, fontSize: 11),
      ),
      Row(
        children: [
          IconButton(
            onPressed: _loading || currentPage <= 1
                ? null
                : () => _load(page: currentPage - 1),
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Halaman sebelumnya',
          ),
          IconButton(
            onPressed: _loading || !hasNextPage
                ? null
                : () => _load(page: currentPage + 1),
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Halaman berikutnya',
          ),
        ],
      ),
    ],
  );
}

class _RipenessPhoto extends StatelessWidget {
  const _RipenessPhoto({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) => Image.network(
    resolveImageUri(url).toString(),
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) =>
        const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
    loadingBuilder: (context, child, progress) => progress == null
        ? child
        : const EmptyPhoto(loading: true, message: 'Memuat foto...'),
  );
}

class _DiagnosisPhoto extends StatelessWidget {
  const _DiagnosisPhoto({required this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return const EmptyPhoto(message: 'Tidak ada foto diagnosis.');
    }
    return Image.network(
      resolveImageUri(url).toString(),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const EmptyPhoto(loading: true, message: 'Memuat foto...'),
    );
  }
}

String? _imageUrl(Diagnosis diagnosis) =>
    diagnosis.imageUrl ?? diagnosis.imagePath;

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

String _formatDate(DateTime? date) {
  if (date == null) return 'Waktu tidak tersedia';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _countsLabel(Map<String, int> counts) =>
    counts.entries.map((entry) => '${entry.key}: ${entry.value}').join(' • ');

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: mutedColor, fontSize: 12),
        ),
        TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    ),
  );
}
