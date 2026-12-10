import 'package:flutter/material.dart';

import '../../data/berry_care_models.dart';
import '../../data/berry_care_service.dart';
import '../../helper/constant.dart';
import '../../helper/session.dart';
import '../../widget/app_widgets.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    required this.onSelectTab,
    required this.service,
    required this.refreshSignal,
    super.key,
  });

  final ValueChanged<int> onSelectTab;
  final BerryCareService service;
  final ValueNotifier<int> refreshSignal;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  DashboardSummary? _summary;
  ClimateReading? _climate;
  List<Alert> _alerts = const [];
  List<_Activity> _activities = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_onRefreshSignal);
    _load();
  }

  @override
  void didUpdateWidget(covariant HomeTab oldWidget) {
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

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final values = await Future.wait<Object?>([
        widget.service.fetchDashboardSummary(),
        widget.service.fetchLatestClimate(),
        widget.service.fetchAlerts(status: 'active', perPage: 100),
        widget.service.fetchDiagnoses(perPage: 100),
      ]);
      if (!mounted) return;
      final summary = values[0] as DashboardSummary;
      final climate = values[1] as ClimateReading?;
      final alerts = (values[2] as ApiPage<Alert>).items;
      final diagnoses = (values[3] as ApiPage<Diagnosis>).items;
      final activities = <_Activity>[
        ...alerts.map(
          (alert) => _Activity(
            title: alert.message,
            subtitle: alert.polybagCode ?? 'Kebun',
            time: alert.createdAt,
            icon: Icons.warning_amber_rounded,
            isAlert: true,
          ),
        ),
        ...diagnoses.map(
          (diagnosis) => _Activity(
            title: diagnosis.label,
            subtitle:
                '${_typeLabel(diagnosis.type)} • ${diagnosis.polybagCode ?? 'Tanpa pot'}',
            time: diagnosis.scannedAt,
            icon: Icons.eco_outlined,
            isAlert: false,
          ),
        ),
      ]..sort((a, b) => (b.time ?? DateTime(0)).compareTo(a.time ?? DateTime(0)));

      setState(() {
        _summary = summary;
        _climate = climate;
        _alerts = alerts;
        _activities = activities.take(8).toList();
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
    final user = Session.current;
    final firstName = user?.name.trim().split(RegExp(r'\s+')).firstOrNull;
    final highestAlert = _highestSeverityAlert(_alerts);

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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HALO,',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: space4),
                    Text(
                      firstName == null || firstName.isEmpty
                          ? 'Operator'
                          : firstName,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: space4),
                    Text(
                      user?.role == 'petani'
                          ? 'Operator Kebun'
                          : (user?.role ?? 'Operator Kebun'),
                      style: const TextStyle(color: mutedColor, fontSize: 11),
                    ),
                  ],
                ),
              ),
              AppIconButton(
                icon: Icons.notifications_none,
                onPressed: () => _showAlerts(context),
              ),
            ],
          ),
          const SizedBox(height: space16),
          if (_loading && _summary == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: space24),
              child: Center(
                child: CircularProgressIndicator(color: primaryColor),
              ),
            )
          else if (_error != null && _summary == null)
            _LoadError(message: _error!, onRetry: _load)
          else ...[
            if (highestAlert != null) ...[
              _AlertBanner(
                alert: highestAlert,
                onTap: () => _showAlerts(context),
              ),
              const SizedBox(height: space16),
            ],
            AppButton(
              label: 'Mulai Pemindaian Tanaman',
              icon: Icons.center_focus_strong,
              trailingIcon: Icons.arrow_forward,
              onPressed: () => widget.onSelectTab(1),
            ),
            const SizedBox(height: space20),
            const SectionHeading(
              title: 'RINGKASAN KEBUN',
              subtitle: 'Data terbaru',
            ),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.thermostat_outlined,
                    label: 'Suhu Kebun',
                    value: _climate == null
                        ? '—'
                        : '${_climate!.temperature.toStringAsFixed(1)}°C',
                    note: _climate == null
                        ? 'Belum ada data iklim'
                        : _timeLabel(_climate!.recordedAt),
                    color: const Color(0xFFFFF7ED),
                    iconColor: const Color(0xFFEA580C),
                  ),
                ),
                const SizedBox(width: space8),
                Expanded(
                  child: _MetricCard(
                    icon: Icons.water_drop_outlined,
                    label: 'Kelembapan Tanah',
                    value: _summary?.averageSoilMoisture == null
                        ? '—'
                        : '${_summary!.averageSoilMoisture!.toStringAsFixed(0)}%',
                    note: 'Rata-rata 7 hari',
                    color: paleGreen,
                    iconColor: primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: space8),
            Row(
              children: [
                Expanded(
                  child: _SummaryPill(
                    label: 'Pot aktif',
                    value: _summary?.activePolybags ?? 0,
                  ),
                ),
                const SizedBox(width: space8),
                Expanded(
                  child: _SummaryPill(
                    label: 'Diagnosis hari ini',
                    value: _summary?.diagnosesToday ?? 0,
                  ),
                ),
                const SizedBox(width: space8),
                Expanded(
                  child: _SummaryPill(
                    label: 'Perlu perhatian',
                    value: _attentionCount(_summary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: space20),
            AppCard(
              key: const ValueKey('ripeness-dashboard-summary'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estimasi kematangan',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: space4),
                  const Text(
                    'Jumlah dari pemindaian terakhir tiap pot aktif • 7 hari',
                    style: TextStyle(color: mutedColor, fontSize: 10),
                  ),
                  const SizedBox(height: space12),
                  if (_summary?.ripenessSummary.polybagCount == 0)
                    const Text(
                      'Belum ada pemindaian kematangan dalam 7 hari terakhir.',
                      style: TextStyle(color: mutedColor, fontSize: 12),
                    )
                  else
                    Wrap(
                      spacing: space8,
                      runSpacing: space8,
                      children: _summary!.ripenessSummary.counts.entries
                          .map(
                            (entry) => _SummaryPill(
                              label: entry.key,
                              value: entry.value,
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: space20),
            SectionHeading(
              title: 'AKTIVITAS TERBARU',
              subtitle: 'Diagnosis dan peringatan',
              trailing: TextButton(
                onPressed: () => widget.onSelectTab(3),
                child: const Text(
                  'Lihat semua',
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (_activities.isEmpty)
              const AppCard(
                child: Text(
                  'Belum ada aktivitas.',
                  style: TextStyle(color: mutedColor, fontSize: 12),
                ),
              )
            else
              ..._activities.map(
                (activity) => Padding(
                  padding: const EdgeInsets.only(bottom: space8),
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: space12,
                      vertical: space12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          activity.icon,
                          color: activity.isAlert ? dangerColor : primaryColor,
                          size: 20,
                        ),
                        const SizedBox(width: space8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activity.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: space4),
                              Text(
                                '${activity.subtitle} • ${_timeLabel(activity.time)}',
                                style: const TextStyle(
                                  color: mutedColor,
                                  fontSize: 11,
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
          ],
        ],
      ),
    );
  }

  int _attentionCount(DashboardSummary? summary) {
    if (summary == null) return 0;
    return (summary.polybagsByStatus['deficient'] ?? 0) +
        (summary.activeAlertsBySeverity.values.fold<int>(0, (a, b) => a + b));
  }

  void _showAlerts(BuildContext context) {
    showAppBottomSheet<void>(
      context: context,
      builder: (context) => _AlertsSheet(
        service: widget.service,
        onChanged: () {
          widget.refreshSignal.value++;
        },
      ),
    );
  }
}

class _AlertsSheet extends StatefulWidget {
  const _AlertsSheet({required this.service, required this.onChanged});

  final BerryCareService service;
  final VoidCallback onChanged;

  @override
  State<_AlertsSheet> createState() => _AlertsSheetState();
}

class _AlertsSheetState extends State<_AlertsSheet> {
  late Future<ApiPage<Alert>> _alerts = widget.service.fetchAlerts(
    status: 'active',
    perPage: 100,
  );
  final Set<int> _resolving = {};

  Future<void> _retry() async {
    setState(
      () =>
          _alerts = widget.service.fetchAlerts(status: 'active', perPage: 100),
    );
  }

  Future<void> _resolve(Alert alert) async {
    setState(() => _resolving.add(alert.id));
    try {
      await widget.service.resolveAlert(alert.id);
      widget.onChanged();
      await _retry();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _resolving.remove(alert.id));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, space8, 20, space24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Peringatan Aktif',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: space4),
        const Text(
          'Pantau dan tandai peringatan yang sudah ditangani.',
          style: TextStyle(color: mutedColor, fontSize: 11),
        ),
        const SizedBox(height: space12),
        Expanded(
          child: FutureBuilder<ApiPage<Alert>>(
            future: _alerts,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(color: primaryColor),
                );
              }
              if (snapshot.hasError) {
                return _LoadError(
                  message: _errorMessage(snapshot.error),
                  onRetry: _retry,
                );
              }
              final items = snapshot.data!.items;
              if (items.isEmpty) {
                return const Center(
                  child: Text(
                    'Tidak ada peringatan aktif.',
                    style: TextStyle(color: mutedColor),
                  ),
                );
              }
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: space8),
                itemBuilder: (context, index) {
                  final alert = items[index];
                  return AppCard(
                    color: alert.severity == 'critical'
                        ? dangerBackground
                        : Colors.white,
                    border: Border.all(
                      color: alert.severity == 'critical'
                          ? dangerBorder
                          : borderColor,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppBadge(
                          label: _severityLabel(alert.severity),
                          danger: alert.severity == 'critical',
                        ),
                        const SizedBox(height: space8),
                        Text(
                          alert.message,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: space4),
                        Text(
                          '${alert.polybagCode ?? 'Kebun'} • ${_timeLabel(alert.createdAt)}',
                          style: const TextStyle(
                            color: mutedColor,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: space8),
                        OutlinedButton(
                          onPressed: _resolving.contains(alert.id)
                              ? null
                              : () => _resolve(alert),
                          child: Text(
                            _resolving.contains(alert.id)
                                ? 'Menyimpan...'
                                : 'Tandai selesai',
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.alert, required this.onTap});
  final Alert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(cardRadius),
    child: Container(
      padding: const EdgeInsets.all(space12),
      decoration: BoxDecoration(
        color: dangerBackground,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(color: dangerBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: dangerColor),
          const SizedBox(width: space8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _severityLabel(alert.severity),
                  style: const TextStyle(
                    color: dangerText,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: space4),
                Text(
                  alert.message,
                  style: const TextStyle(
                    color: dangerMuted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                Text(
                  alert.polybagCode ?? 'Kebun',
                  style: const TextStyle(color: dangerMuted, fontSize: 10),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: dangerMuted),
        ],
      ),
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.note,
    required this.color,
    required this.iconColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final String note;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(space12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 31,
          height: 31,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          child: Icon(icon, size: 18, color: iconColor),
        ),
        const SizedBox(height: space12),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: mutedColor, fontSize: 11),
        ),
        const SizedBox(height: space4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        Text(
          note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: mutedColor, fontSize: 10),
        ),
      ],
    ),
  );
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: space8, vertical: space12),
    child: Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: primaryColor,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 9, color: mutedColor),
        ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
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

class _Activity {
  const _Activity({
    required this.title,
    required this.subtitle,
    required this.time,
    required this.icon,
    required this.isAlert,
  });
  final String title;
  final String subtitle;
  final DateTime? time;
  final IconData icon;
  final bool isAlert;
}

Alert? _highestSeverityAlert(List<Alert> alerts) {
  const rank = {'critical': 3, 'warning': 2, 'info': 1};
  if (alerts.isEmpty) return null;
  return alerts.reduce(
    (a, b) => (rank[a.severity] ?? 0) >= (rank[b.severity] ?? 0) ? a : b,
  );
}

String _severityLabel(String severity) => switch (severity) {
  'critical' => 'Kritis',
  'warning' => 'Waspada',
  _ => 'Informasi',
};

String _typeLabel(String type) => switch (type) {
  'leaf' => 'Daun',
  'fruit' => 'Buah',
  _ => type,
};

String _timeLabel(DateTime? date) {
  if (date == null) return 'Waktu tidak tersedia';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _errorMessage(Object? error) =>
    error is ApiException ? error.message : 'Terjadi kesalahan. Coba lagi.';
