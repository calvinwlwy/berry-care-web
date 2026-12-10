import 'package:berry_care_mobile/data/berry_care_models.dart';
import 'package:berry_care_mobile/data/berry_care_service.dart';
import 'package:image_picker/image_picker.dart';

class FakeBerryCareService extends BerryCareService {
  ApiPage<Polybag> polybags = const ApiPage(
    items: [],
    currentPage: 1,
    lastPage: 1,
    total: 0,
  );
  ApiPage<Diagnosis> diagnoses = const ApiPage(
    items: [],
    currentPage: 1,
    lastPage: 1,
    total: 0,
  );
  ApiPage<RipenessScan> ripenessScans = const ApiPage(
    items: [],
    currentPage: 1,
    lastPage: 1,
    total: 0,
  );
  ApiPage<Alert> alerts = const ApiPage(
    items: [],
    currentPage: 1,
    lastPage: 1,
    total: 0,
  );
  List<Block> blocks = const [];
  List<SensorReading> readings = const [];
  ClimateReading? climate;
  DashboardSummary summary = const DashboardSummary(
    activePolybags: 0,
    polybagsByStatus: {},
    activeAlertsBySeverity: {},
    latestClimate: null,
    diagnosesToday: 0,
    soilMoistureAverages: [],
  );
  Object? polybagFailure;
  Object? blocksFailure;
  Object? diagnosisFailure;
  Object? ripenessFailure;
  Object? alertFailure;
  Object? summaryFailure;
  Object? climateFailure;
  Object? readingsFailure;
  Diagnosis? createdDiagnosis;
  int createDiagnosisCalls = 0;
  int? lastDiagnosisPolybagId;
  String? lastDiagnosisType;
  String? lastDiagnosisLabel;
  String? lastDiagnosisSeverity;
  String? lastDiagnosisNotes;
  DateTime? lastDiagnosisScannedAt;
  double? lastDiagnosisConfidence;
  List<Map<String, dynamic>>? lastDiagnosisDetections;
  String? lastDiagnosisModelName;
  String? lastDiagnosisImageName;
  RipenessScan? createdRipenessScan = const RipenessScan(
    id: 99,
    polybagId: 5,
    polybagCode: 'POT-05',
    counts: {},
    detections: null,
    modelName: null,
    imagePath: null,
    imageUrl: null,
    scannedAt: null,
    createdAt: null,
    isAiAssisted: false,
  );
  int createRipenessScanCalls = 0;
  int? lastRipenessPolybagId;
  Map<String, int>? lastRipenessCounts;
  List<Map<String, dynamic>>? lastRipenessDetections;
  String? lastRipenessModelName;
  String? lastRipenessImageName;
  String? lastPolybagQuery;
  int? resolvedAlertId;
  Future<void> Function()? _onUnauthorized;

  @override
  Future<void> Function()? get onUnauthorized => _onUnauthorized;

  @override
  set onUnauthorized(Future<void> Function()? callback) =>
      _onUnauthorized = callback;

  @override
  Future<ApiPage<Polybag>> fetchPolybags({
    int page = 1,
    String? query,
    String? block,
    int perPage = 15,
  }) async {
    if (polybagFailure != null) throw polybagFailure!;
    lastPolybagQuery = query;
    final filtered = polybags.items.where((pot) {
      final matchesQuery =
          query == null ||
          query.isEmpty ||
          pot.code.toLowerCase().contains(query.toLowerCase()) ||
          pot.location?.toLowerCase().contains(query.toLowerCase()) == true;
      final matchesBlock = block == null || block.isEmpty || pot.block == block;
      return matchesQuery && matchesBlock;
    }).toList();
    return ApiPage(
      items: filtered,
      currentPage: page,
      lastPage: polybags.lastPage,
      total: polybags.total == 0 ? filtered.length : polybags.total,
    );
  }

  @override
  Future<Polybag> fetchPolybag(int id) async {
    if (polybagFailure != null) throw polybagFailure!;
    return polybags.items.firstWhere((polybag) => polybag.id == id);
  }

  @override
  Future<List<Block>> fetchBlocks() async {
    if (blocksFailure != null) throw blocksFailure!;
    return blocks;
  }

  @override
  Future<ApiPage<SensorReading>> fetchReadings(
    int polybagId, {
    int page = 1,
    int perPage = 100,
    DateTime? from,
    DateTime? to,
  }) async {
    if (readingsFailure != null) throw readingsFailure!;
    return ApiPage(
      items: readings,
      currentPage: page,
      lastPage: 1,
      total: readings.length,
    );
  }

  @override
  Future<ClimateReading?> fetchLatestClimate() async {
    if (climateFailure != null) throw climateFailure!;
    return climate;
  }

  @override
  Future<ApiPage<Diagnosis>> fetchDiagnoses({
    int page = 1,
    String? type,
    int perPage = 15,
  }) async {
    if (diagnosisFailure != null) throw diagnosisFailure!;
    final items = diagnoses.items
        .where((diagnosis) => type == null || diagnosis.type == type)
        .toList();
    return ApiPage(
      items: items,
      currentPage: page,
      lastPage: diagnoses.lastPage,
      total: diagnoses.total == 0 ? items.length : diagnoses.total,
    );
  }

  @override
  Future<Diagnosis> createDiagnosis({
    required int polybagId,
    required String type,
    required String label,
    required String severity,
    required String? notes,
    required DateTime scannedAt,
    required XFile image,
    double? confidence,
    List<Map<String, dynamic>>? detections,
    String? modelName,
  }) async {
    if (diagnosisFailure != null) throw diagnosisFailure!;
    createDiagnosisCalls++;
    lastDiagnosisPolybagId = polybagId;
    lastDiagnosisType = type;
    lastDiagnosisLabel = label;
    lastDiagnosisSeverity = severity;
    lastDiagnosisNotes = notes;
    lastDiagnosisScannedAt = scannedAt;
    lastDiagnosisConfidence = confidence;
    lastDiagnosisDetections = detections;
    lastDiagnosisModelName = modelName;
    lastDiagnosisImageName = image.name;
    if (createdDiagnosis == null) {
      throw StateError('Set createdDiagnosis before saving a finding.');
    }
    return createdDiagnosis!;
  }

  @override
  Future<ApiPage<RipenessScan>> fetchRipenessScans({
    int page = 1,
    int? polybagId,
    int perPage = 15,
  }) async {
    if (ripenessFailure != null) throw ripenessFailure!;
    final scans = ripenessScans.items
        .where((scan) => polybagId == null || scan.polybagId == polybagId)
        .toList();
    return ApiPage(
      items: scans,
      currentPage: page,
      lastPage: ripenessScans.lastPage,
      total: ripenessScans.total == 0 ? scans.length : ripenessScans.total,
    );
  }

  @override
  Future<RipenessScan> createRipenessScan({
    required int polybagId,
    required Map<String, int> counts,
    required DateTime scannedAt,
    required XFile image,
    List<Map<String, dynamic>>? detections,
    String? modelName,
  }) async {
    if (ripenessFailure != null) throw ripenessFailure!;
    createRipenessScanCalls++;
    lastRipenessPolybagId = polybagId;
    lastRipenessCounts = counts;
    lastRipenessDetections = detections;
    lastRipenessModelName = modelName;
    lastRipenessImageName = image.name;
    return createdRipenessScan ??
        const RipenessScan(
          id: 99,
          polybagId: 5,
          polybagCode: 'POT-05',
          counts: {},
          detections: null,
          modelName: null,
          imagePath: null,
          imageUrl: null,
          scannedAt: null,
          createdAt: null,
          isAiAssisted: false,
        );
  }

  @override
  Future<ApiPage<Alert>> fetchAlerts({
    int page = 1,
    String status = 'active',
    String? severity,
    int perPage = 100,
  }) async {
    if (alertFailure != null) throw alertFailure!;
    return alerts;
  }

  @override
  Future<Alert> resolveAlert(int alertId) async {
    resolvedAlertId = alertId;
    return alerts.items.firstWhere((alert) => alert.id == alertId);
  }

  @override
  Future<DashboardSummary> fetchDashboardSummary() async {
    if (summaryFailure != null) throw summaryFailure!;
    return summary;
  }
}
