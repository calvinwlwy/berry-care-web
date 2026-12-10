class ApiPage<T> {
  const ApiPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasNextPage => currentPage < lastPage;
}

class Block {
  const Block({required this.name, required this.polybagsCount});

  final String name;
  final int polybagsCount;

  factory Block.fromJson(Map<String, dynamic> json) => Block(
    name: json['block'] as String? ?? '',
    polybagsCount: _intValue(json['polybags_count']),
  );
}

class SensorReading {
  const SensorReading({
    required this.id,
    required this.polybagId,
    required this.soilMoisture,
    required this.nitrogen,
    required this.phosphorus,
    required this.potassium,
    required this.recordedAt,
  });

  final int id;
  final int polybagId;
  final double soilMoisture;
  final double nitrogen;
  final double phosphorus;
  final double potassium;
  final DateTime? recordedAt;

  factory SensorReading.fromJson(Map<String, dynamic> json) => SensorReading(
    id: _intValue(json['id']),
    polybagId: _intValue(json['polybag_id']),
    soilMoisture: _doubleValue(json['soil_moisture']),
    nitrogen: _doubleValue(json['nitrogen']),
    phosphorus: _doubleValue(json['phosphorus']),
    potassium: _doubleValue(json['potassium']),
    recordedAt: _dateValue(json['recorded_at']),
  );
}

class Polybag {
  const Polybag({
    required this.id,
    required this.code,
    required this.block,
    required this.location,
    required this.isActive,
    required this.status,
    required this.violations,
    required this.latestReading,
  });

  final int id;
  final String code;
  final String block;
  final String? location;
  final bool isActive;
  final String status;
  final List<Map<String, dynamic>> violations;
  final SensorReading? latestReading;

  bool get needsAttention => status == 'deficient' || status == 'unknown';

  factory Polybag.fromJson(Map<String, dynamic> json) {
    final readingJson = json['latest_reading'];
    final violationJson = json['violations'];
    return Polybag(
      id: _intValue(json['id']),
      code: json['code'] as String? ?? '',
      block: json['block'] as String? ?? '',
      location: json['location'] as String?,
      isActive: json['is_active'] == true || json['is_active'] == 1,
      status: json['status'] as String? ?? 'unknown',
      violations: violationJson is List
          ? violationJson.whereType<Map>().map(_stringMap).toList()
          : const [],
      latestReading: readingJson is Map
          ? SensorReading.fromJson(_stringMap(readingJson))
          : null,
    );
  }
}

class ClimateReading {
  const ClimateReading({
    required this.id,
    required this.temperature,
    required this.humidity,
    required this.recordedAt,
  });

  final int id;
  final double temperature;
  final double humidity;
  final DateTime? recordedAt;

  factory ClimateReading.fromJson(Map<String, dynamic> json) => ClimateReading(
    id: _intValue(json['id']),
    temperature: _doubleValue(json['temperature']),
    humidity: _doubleValue(json['humidity']),
    recordedAt: _dateValue(json['recorded_at']),
  );
}

class Diagnosis {
  const Diagnosis({
    required this.id,
    required this.polybagId,
    required this.polybagCode,
    required this.type,
    required this.label,
    required this.confidence,
    required this.severity,
    required this.notes,
    required this.imagePath,
    required this.imageUrl,
    required this.scannedAt,
    required this.createdAt,
    this.detections,
    this.modelName,
    this.categoryLabel,
    this.recommendation,
    this.isAiAssisted = false,
  });

  final int id;
  final int? polybagId;
  final String? polybagCode;
  final String type;
  final String label;
  final double? confidence;
  final String severity;
  final String? notes;
  final String? imagePath;
  final String? imageUrl;
  final DateTime? scannedAt;
  final DateTime? createdAt;
  final List<Map<String, dynamic>>? detections;
  final String? modelName;
  final String? categoryLabel;
  final String? recommendation;
  final bool isAiAssisted;

  factory Diagnosis.fromJson(Map<String, dynamic> json) {
    final polybag = json['polybag'];
    final detectionsJson = json['detections'];
    return Diagnosis(
      id: _intValue(json['id']),
      polybagId: json['polybag_id'] == null
          ? null
          : _intValue(json['polybag_id']),
      polybagCode: polybag is Map
          ? _stringMap(polybag)['code'] as String?
          : json['polybag_code'] as String?,
      type: json['type'] as String? ?? '',
      label: json['label'] as String? ?? '',
      confidence: _nullableDoubleValue(json['confidence']),
      severity: json['severity'] as String? ?? '',
      notes: json['notes'] as String?,
      imagePath: json['image_path'] as String?,
      imageUrl: json['image_url'] as String?,
      scannedAt: _dateValue(json['scanned_at']),
      createdAt: _dateValue(json['created_at']),
      detections: detectionsJson is List
          ? detectionsJson.whereType<Map>().map(_stringMap).toList()
          : null,
      modelName: json['model_name'] as String?,
      categoryLabel: json['kategori_label'] as String?,
      recommendation: json['recommendation'] as String?,
      isAiAssisted:
          json['is_ai_assisted'] as bool? ??
          (json['model_name'] != null || detectionsJson is List),
    );
  }
}

class RipenessScan {
  const RipenessScan({
    required this.id,
    required this.polybagId,
    required this.polybagCode,
    required this.counts,
    required this.detections,
    required this.modelName,
    required this.imagePath,
    required this.imageUrl,
    required this.scannedAt,
    required this.createdAt,
    required this.isAiAssisted,
  });

  final int id;
  final int polybagId;
  final String? polybagCode;
  final Map<String, int> counts;
  final List<Map<String, dynamic>>? detections;
  final String? modelName;
  final String? imagePath;
  final String? imageUrl;
  final DateTime? scannedAt;
  final DateTime? createdAt;
  final bool isAiAssisted;

  factory RipenessScan.fromJson(Map<String, dynamic> json) {
    final countsJson = json['counts'];
    final detectionsJson = json['detections'];
    return RipenessScan(
      id: _intValue(json['id']),
      polybagId: _intValue(json['polybag_id']),
      polybagCode: json['polybag_code'] as String?,
      counts: countsJson is Map
          ? countsJson.map(
              (key, value) => MapEntry(key.toString(), _intValue(value)),
            )
          : const {},
      detections: detectionsJson is List
          ? detectionsJson.whereType<Map>().map(_stringMap).toList()
          : null,
      modelName: json['model_name'] as String?,
      imagePath: json['image_path'] as String?,
      imageUrl: json['image_url'] as String?,
      scannedAt: _dateValue(json['scanned_at']),
      createdAt: _dateValue(json['created_at']),
      isAiAssisted:
          json['is_ai_assisted'] as bool? ??
          (json['model_name'] != null || detectionsJson is List),
    );
  }
}

class RipenessSummary {
  const RipenessSummary({
    this.polybagCount = 0,
    this.counts = const {},
    this.latestScannedAt,
  });

  final int polybagCount;
  final Map<String, int> counts;
  final DateTime? latestScannedAt;

  factory RipenessSummary.fromJson(Map<String, dynamic> json) {
    final countsJson = json['counts'];
    return RipenessSummary(
      polybagCount: _intValue(json['polybag_count']),
      counts: countsJson is Map
          ? countsJson.map(
              (key, value) => MapEntry(key.toString(), _intValue(value)),
            )
          : const {},
      latestScannedAt: _dateValue(json['latest_scanned_at']),
    );
  }
}

class Alert {
  const Alert({
    required this.id,
    required this.polybagId,
    required this.polybagCode,
    required this.type,
    required this.severity,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final int? polybagId;
  final String? polybagCode;
  final String type;
  final String severity;
  final String message;
  final String status;
  final DateTime? createdAt;

  factory Alert.fromJson(Map<String, dynamic> json) => Alert(
    id: _intValue(json['id']),
    polybagId: json['polybag_id'] == null
        ? null
        : _intValue(json['polybag_id']),
    polybagCode: json['polybag_code'] as String?,
    type: json['type'] as String? ?? '',
    severity: json['severity'] as String? ?? 'info',
    message: json['message'] as String? ?? '',
    status: json['status'] as String? ?? '',
    createdAt: _dateValue(json['created_at']),
  );
}

class DailySoilAverage {
  const DailySoilAverage({required this.date, required this.average});

  final DateTime? date;
  final double? average;

  factory DailySoilAverage.fromJson(Map<String, dynamic> json) =>
      DailySoilAverage(
        date: _dateValue(json['date']),
        average: _nullableDoubleValue(json['average_soil_moisture']),
      );
}

class DashboardSummary {
  const DashboardSummary({
    required this.activePolybags,
    required this.polybagsByStatus,
    required this.activeAlertsBySeverity,
    required this.latestClimate,
    required this.diagnosesToday,
    required this.soilMoistureAverages,
    this.ripenessSummary = const RipenessSummary(),
  });

  final int activePolybags;
  final Map<String, int> polybagsByStatus;
  final Map<String, int> activeAlertsBySeverity;
  final ClimateReading? latestClimate;
  final int diagnosesToday;
  final List<DailySoilAverage> soilMoistureAverages;
  final RipenessSummary ripenessSummary;

  double? get averageSoilMoisture {
    final values = soilMoistureAverages
        .map((item) => item.average)
        .whereType<double>()
        .toList();
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    final statusJson = json['polybags_by_status'];
    final severityJson = json['active_alerts_by_severity'];
    final climateJson = json['latest_climate'];
    final averagesJson = json['average_soil_moisture_last_7_days'];
    final ripenessJson = json['ripeness_summary'];
    return DashboardSummary(
      activePolybags: _intValue(json['active_polybags']),
      polybagsByStatus: statusJson is Map ? _intMap(statusJson) : const {},
      activeAlertsBySeverity: severityJson is Map
          ? _intMap(severityJson)
          : const {},
      latestClimate: climateJson is Map
          ? ClimateReading.fromJson(_stringMap(climateJson))
          : null,
      diagnosesToday: _intValue(json['diagnoses_today']),
      soilMoistureAverages: averagesJson is List
          ? averagesJson
                .whereType<Map>()
                .map((item) => DailySoilAverage.fromJson(_stringMap(item)))
                .toList()
          : const [],
      ripenessSummary: ripenessJson is Map
          ? RipenessSummary.fromJson(_stringMap(ripenessJson))
          : const RipenessSummary(),
    );
  }
}

Map<String, dynamic> _stringMap(Map<dynamic, dynamic> value) =>
    value.map((key, value) => MapEntry(key.toString(), value));

Map<String, int> _intMap(Map<dynamic, dynamic> value) =>
    value.map((key, value) => MapEntry(key.toString(), _intValue(value)));

int _intValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _doubleValue(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

double? _nullableDoubleValue(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

DateTime? _dateValue(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
