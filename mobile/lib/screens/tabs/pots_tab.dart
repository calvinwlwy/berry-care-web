import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/berry_care_models.dart';
import '../../data/berry_care_service.dart';
import '../../helper/constant.dart';
import '../../widget/app_widgets.dart';

class PotsTab extends StatefulWidget {
  const PotsTab({
    required this.service,
    required this.refreshSignal,
    super.key,
  });

  final BerryCareService service;
  final ValueNotifier<int> refreshSignal;

  @override
  State<PotsTab> createState() => _PotsTabState();
}

class _PotsTabState extends State<PotsTab> {
  final _search = TextEditingController();
  Timer? _searchTimer;
  ApiPage<Polybag>? _page;
  List<Block> _blocks = const [];
  List<Alert> _alerts = const [];
  final Map<int, List<SensorReading>> _readings = {};
  final Set<int> _loadingReadings = {};
  String _block = '';
  bool _attentionOnly = false;
  bool _loading = true;
  String? _error;
  int? _expandedPot;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_onRefreshSignal);
    _load();
  }

  @override
  void didUpdateWidget(covariant PotsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      oldWidget.refreshSignal.removeListener(_onRefreshSignal);
      widget.refreshSignal.addListener(_onRefreshSignal);
    }
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_onRefreshSignal);
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onRefreshSignal() => _load();

  Future<void> _load({int page = 1}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final values = await Future.wait<Object>([
        widget.service.fetchPolybags(
          page: page,
          query: _search.text,
          block: _block.isEmpty ? null : _block,
          perPage: 15,
        ),
        widget.service.fetchBlocks(),
        widget.service.fetchAlerts(status: 'active', perPage: 100),
      ]);
      if (!mounted) return;
      setState(() {
        _page = values[0] as ApiPage<Polybag>;
        _blocks = values[1] as List<Block>;
        _alerts = (values[2] as ApiPage<Alert>).items;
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

  void _searchChanged(String _) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 350), () => _load());
  }

  List<Polybag> get _visiblePolybags {
    final pots = _page?.items ?? const <Polybag>[];
    if (!_attentionOnly) return pots;
    final alertedIds = _alerts
        .map((alert) => alert.polybagId)
        .whereType<int>()
        .toSet();
    return pots
        .where((pot) => pot.needsAttention || alertedIds.contains(pot.id))
        .toList();
  }

  Future<void> _togglePot(Polybag pot) async {
    if (_expandedPot == pot.id) {
      setState(() => _expandedPot = null);
      return;
    }
    setState(() => _expandedPot = pot.id);
    if (_readings.containsKey(pot.id)) return;
    setState(() => _loadingReadings.add(pot.id));
    try {
      final readings = await widget.service.fetchReadings(
        pot.id,
        perPage: 100,
        from: DateTime.now().subtract(const Duration(days: 7)),
      );
      if (!mounted) return;
      setState(() => _readings[pot.id] = readings.items);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _loadingReadings.remove(pot.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pots = _visiblePolybags;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        pagePadding,
        space16,
        pagePadding,
        space24,
      ),
      children: [
        const ScreenHeader(title: 'Status Pot', eyebrow: 'TELEMETRI KEBUN'),
        SizedBox(
          height: 48,
          child: TextField(
            key: const ValueKey('polybag-search'),
            controller: _search,
            onChanged: _searchChanged,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: 'Cari kode pot atau lokasi...',
              hintStyle: const TextStyle(color: mutedColor, fontSize: 11),
              prefixIcon: const Icon(Icons.search, color: mutedColor, size: 19),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        _load();
                      },
                      icon: const Icon(Icons.close, size: 17),
                    ),
            ),
          ),
        ),
        const SizedBox(height: space8),
        Wrap(
          spacing: space8,
          runSpacing: space8,
          children: [
            FilterChip(
              label: const Text('Semua blok'),
              selected: _block.isEmpty,
              onSelected: (_) {
                setState(() => _block = '');
                _load();
              },
            ),
            ..._blocks.map(
              (block) => FilterChip(
                key: ValueKey('block-${block.name}'),
                label: Text(block.name),
                selected: _block == block.name,
                onSelected: (_) {
                  setState(
                    () => _block = _block == block.name ? '' : block.name,
                  );
                  _load();
                },
              ),
            ),
            FilterChip(
              key: const ValueKey('attention-filter'),
              label: const Text('Perlu Perhatian'),
              selected: _attentionOnly,
              onSelected: (value) => setState(() => _attentionOnly = value),
            ),
          ],
        ),
        const SizedBox(height: space12),
        if (_loading && _page == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: space24),
            child: Center(
              child: CircularProgressIndicator(color: primaryColor),
            ),
          )
        else if (_error != null && _page == null)
          _ErrorCard(message: _error!, onRetry: _load)
        else if (pots.isEmpty)
          const AppCard(
            padding: EdgeInsets.symmetric(
              vertical: space24,
              horizontal: space16,
            ),
            child: Column(
              children: [
                Icon(Icons.spa_outlined, color: subtleColor, size: 32),
                SizedBox(height: space8),
                Text(
                  'Belum ada pot.',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
                SizedBox(height: space4),
                Text(
                  'Periksa kata kunci atau filter blok.',
                  style: TextStyle(color: mutedColor, fontSize: 11),
                ),
              ],
            ),
          )
        else ...[
          Text(
            '${_page?.total ?? pots.length} POT DITEMUKAN',
            style: const TextStyle(
              color: mutedColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: space8),
          ...pots.map(
            (pot) => Padding(
              padding: const EdgeInsets.only(bottom: space8),
              child: _PotCard(
                pot: pot,
                alerts: _alerts
                    .where((alert) => alert.polybagId == pot.id)
                    .toList(),
                expanded: _expandedPot == pot.id,
                readings: _readings[pot.id] ?? const [],
                loadingReadings: _loadingReadings.contains(pot.id),
                onTap: () => _togglePot(pot),
              ),
            ),
          ),
          _PageControls(
            page: _page!,
            loading: _loading,
            onPage: (page) => _load(page: page),
          ),
        ],
      ],
    );
  }
}

class _PotCard extends StatelessWidget {
  const _PotCard({
    required this.pot,
    required this.alerts,
    required this.expanded,
    required this.readings,
    required this.loadingReadings,
    required this.onTap,
  });

  final Polybag pot;
  final List<Alert> alerts;
  final bool expanded;
  final List<SensorReading> readings;
  final bool loadingReadings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final latest =
        pot.latestReading ?? (readings.isNotEmpty ? readings.first : null);
    final needsAttention = pot.needsAttention || alerts.isNotEmpty;
    final violations = pot.violations
        .map((item) => item['label']?.toString())
        .whereType<String>()
        .toList();
    final statusLabel = pot.status == 'optimal'
        ? 'Optimal'
        : pot.status == 'deficient'
        ? (violations.isEmpty ? 'Perlu perhatian' : violations.join(', '))
        : 'Belum ada data';

    return AppCard(
      padding: EdgeInsets.zero,
      border: Border.all(color: needsAttention ? dangerBorder : borderColor),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                color: needsAttention ? dangerColor : primaryColor,
              ),
              Expanded(
                child: Column(
                  children: [
                    InkWell(
                      key: ValueKey('pot-card-${pot.id}'),
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.all(space12),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: needsAttention
                                    ? dangerBackground
                                    : paleGreen,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.spa_outlined,
                                color: needsAttention
                                    ? dangerColor
                                    : primaryColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: space8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        pot.code,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: space4),
                                      AppBadge(label: 'BLOK ${pot.block}'),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    statusLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: needsAttention
                                          ? dangerMuted
                                          : mutedColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              expanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              color: mutedColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      child: expanded
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(
                                space12,
                                0,
                                space12,
                                space12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Divider(height: 1),
                                  const SizedBox(height: space12),
                                  if (loadingReadings)
                                    const Center(
                                      child: CircularProgressIndicator(
                                        color: primaryColor,
                                      ),
                                    )
                                  else if (latest == null)
                                    const Text(
                                      'Belum ada pembacaan sensor untuk pot ini.',
                                      style: TextStyle(
                                        color: mutedColor,
                                        fontSize: 11,
                                      ),
                                    )
                                  else ...[
                                    const Text(
                                      'PEMBACAAN TERAKHIR',
                                      style: TextStyle(
                                        color: mutedColor,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: space8),
                                    Wrap(
                                      spacing: space12,
                                      runSpacing: space8,
                                      children: [
                                        _ReadingValue(
                                          label: 'Kadar air',
                                          value:
                                              '${latest.soilMoisture.toStringAsFixed(1)}%',
                                        ),
                                        _ReadingValue(
                                          label: 'Nitrogen',
                                          value: latest.nitrogen
                                              .toStringAsFixed(1),
                                        ),
                                        _ReadingValue(
                                          label: 'Fosfor',
                                          value: latest.phosphorus
                                              .toStringAsFixed(1),
                                        ),
                                        _ReadingValue(
                                          label: 'Kalium',
                                          value: latest.potassium
                                              .toStringAsFixed(1),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: space8),
                                    Text(
                                      _formatDate(latest.recordedAt),
                                      style: const TextStyle(
                                        color: mutedColor,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: space8),
                                  OutlinedButton.icon(
                                    key: ValueKey('pot-trend-${pot.id}'),
                                    onPressed: readings.isEmpty
                                        ? null
                                        : () => showAppBottomSheet<void>(
                                            context: context,
                                            builder: (_) => _TrendSheet(
                                              pot: pot,
                                              readings: readings,
                                            ),
                                          ),
                                    icon: const Icon(
                                      Icons.show_chart,
                                      size: 16,
                                    ),
                                    label: const Text('Lihat Tren 7 Hari'),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadingValue extends StatelessWidget {
  const _ReadingValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 120,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        Text(label, style: const TextStyle(color: mutedColor, fontSize: 10)),
      ],
    ),
  );
}

class _PageControls extends StatelessWidget {
  const _PageControls({
    required this.page,
    required this.loading,
    required this.onPage,
  });
  final ApiPage<Polybag> page;
  final bool loading;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        'Halaman ${page.currentPage} dari ${page.lastPage}',
        style: const TextStyle(color: mutedColor, fontSize: 11),
      ),
      Row(
        children: [
          IconButton(
            tooltip: 'Halaman sebelumnya',
            onPressed: loading || page.currentPage <= 1
                ? null
                : () => onPage(page.currentPage - 1),
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            onPressed: loading || !page.hasNextPage
                ? null
                : () => onPage(page.currentPage + 1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    ],
  );
}

class _TrendSheet extends StatelessWidget {
  const _TrendSheet({required this.pot, required this.readings});
  final Polybag pot;
  final List<SensorReading> readings;

  @override
  Widget build(BuildContext context) {
    final sorted =
        readings.where((reading) => reading.recordedAt != null).toList()
          ..sort((a, b) => a.recordedAt!.compareTo(b.recordedAt!));
    final values = sorted.map((reading) => reading.soilMoisture).toList();
    final average = values.isEmpty
        ? null
        : values.reduce((a, b) => a + b) / values.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, space8, 20, space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tren 7 Hari • ${pot.code}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: space4),
          const Text(
            'Kadar air dari pembacaan sensor tersimpan.',
            style: TextStyle(color: mutedColor, fontSize: 11),
          ),
          const SizedBox(height: space16),
          if (sorted.isEmpty)
            const Expanded(
              child: Center(
                child: Text(
                  'Belum ada data tren.',
                  style: TextStyle(color: mutedColor),
                ),
              ),
            )
          else
            Expanded(
              child: AppCard(
                child: CustomPaint(
                  painter: _TrendPainter(
                    values: values,
                    labels: sorted
                        .map((reading) => reading.recordedAt!)
                        .toList(),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          const SizedBox(height: space12),
          Text(
            average == null
                ? 'Belum ada rata-rata.'
                : 'Rata-rata kadar air ${average.toStringAsFixed(1)}%',
            style: const TextStyle(color: mutedColor, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.values, required this.labels});
  final List<double> values;
  final List<DateTime> labels;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.isEmpty) return;
    const left = 34.0;
    const top = 14.0;
    const bottom = 25.0;
    final width = math.max(0, size.width - left - 8);
    final height = math.max(0, size.height - top - bottom);
    final grid = Paint()..color = borderColor;
    for (var index = 0; index <= 4; index++) {
      final y = top + height * index / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width - 4, y), grid);
    }
    final minValue = math.max(0, values.reduce(math.min) - 5);
    final maxValue = math.min(100, values.reduce(math.max) + 5);
    final range = math.max(1.0, maxValue - minValue);
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? left + width / 2
          : left + width * i / (values.length - 1);
      final y = top + height * (1 - (values[i] - minValue) / range);
      points.add(Offset(x, y));
    }
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = primaryColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 3, Paint()..color = primaryColor);
      if (i == 0 || i == points.length - 1 || i == points.length ~/ 2) {
        final date = labels[i].toLocal();
        final text = TextPainter(
          text: TextSpan(
            text: '${date.day}/${date.month}',
            style: const TextStyle(color: mutedColor, fontSize: 9),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(
          canvas,
          Offset(points[i].dx - text.width / 2, size.height - bottom + 7),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values) ||
      !listEquals(oldDelegate.labels, labels);
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});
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
        const SizedBox(height: space8),
        TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    ),
  );
}

String _formatDate(DateTime? date) {
  if (date == null) return 'Waktu tidak tersedia';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
