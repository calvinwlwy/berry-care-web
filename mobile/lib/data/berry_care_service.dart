import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../helper/constant.dart';
import '../helper/session.dart';
import 'berry_care_models.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.errors = const {},
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final Map<String, List<String>> errors;
  final bool isNetworkError;

  String? firstErrorFor(String field) => errors[field]?.firstOrNull;

  @override
  String toString() => message;
}

abstract class BerryCareService {
  Future<ApiPage<Polybag>> fetchPolybags({
    int page = 1,
    String? query,
    String? block,
    int perPage = 15,
  });

  Future<Polybag> fetchPolybag(int id);

  Future<List<Block>> fetchBlocks();

  Future<ApiPage<SensorReading>> fetchReadings(
    int polybagId, {
    int page = 1,
    int perPage = 100,
    DateTime? from,
    DateTime? to,
  });

  Future<ClimateReading?> fetchLatestClimate();

  Future<ApiPage<Diagnosis>> fetchDiagnoses({
    int page = 1,
    String? type,
    int perPage = 15,
  });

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
  });

  Future<ApiPage<RipenessScan>> fetchRipenessScans({
    int page = 1,
    int? polybagId,
    int perPage = 15,
  });

  Future<RipenessScan> createRipenessScan({
    required int polybagId,
    required Map<String, int> counts,
    required DateTime scannedAt,
    required XFile image,
    List<Map<String, dynamic>>? detections,
    String? modelName,
  });

  Future<ApiPage<Alert>> fetchAlerts({
    int page = 1,
    String status = 'active',
    String? severity,
    int perPage = 100,
  });

  Future<Alert> resolveAlert(int alertId);

  Future<DashboardSummary> fetchDashboardSummary();

  Future<void> Function()? onUnauthorized;
}

class ApiService extends BerryCareService {
  ApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUri = Uri.parse(baseUrl ?? apiUrl);

  final http.Client _client;
  final Uri _baseUri;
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
    final json = await _getJson('/polybags', {
      'page': '$page',
      'per_page': '$perPage',
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      if (block != null && block.isNotEmpty) 'block': block,
    });
    return _page(json, Polybag.fromJson);
  }

  @override
  Future<Polybag> fetchPolybag(int id) async {
    final json = await _getJson('/polybags/$id');
    return Polybag.fromJson(_data(json));
  }

  @override
  Future<List<Block>> fetchBlocks() async {
    final json = await _getJson('/blocks');
    return _listData(json).map(Block.fromJson).toList();
  }

  @override
  Future<ApiPage<SensorReading>> fetchReadings(
    int polybagId, {
    int page = 1,
    int perPage = 100,
    DateTime? from,
    DateTime? to,
  }) async {
    final json = await _getJson('/polybags/$polybagId/readings', {
      'page': '$page',
      'per_page': '$perPage',
      if (from != null) 'from': from.toIso8601String(),
      if (to != null) 'to': to.toIso8601String(),
    });
    return _page(json, SensorReading.fromJson);
  }

  @override
  Future<ClimateReading?> fetchLatestClimate() async {
    final json = await _getJson('/climate/latest');
    final data = json['data'];
    if (data == null) return null;
    if (data is! Map) {
      throw const ApiException(message: 'Respons server tidak valid.');
    }
    return ClimateReading.fromJson(_stringMap(data));
  }

  @override
  Future<ApiPage<Diagnosis>> fetchDiagnoses({
    int page = 1,
    String? type,
    int perPage = 15,
  }) async {
    final json = await _getJson('/diagnoses', {
      'page': '$page',
      'per_page': '$perPage',
      if (type != null && type.isNotEmpty) 'type': type,
    });
    return _page(json, Diagnosis.fromJson);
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
    final extension = image.name.split('.').last.toLowerCase();
    if (extension != 'jpg' && extension != 'jpeg' && extension != 'png') {
      throw const ApiException(
        message: 'Foto harus berformat JPG atau PNG.',
        statusCode: 422,
        errors: {
          'image': ['Foto harus berformat JPG atau PNG.'],
        },
      );
    }
    final bytes = await image.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw const ApiException(
        message: 'Ukuran foto maksimal 5 MB.',
        statusCode: 422,
        errors: {
          'image': ['Ukuran foto maksimal 5 MB.'],
        },
      );
    }
    final request = http.MultipartRequest('POST', _uri('/diagnoses'))
      ..headers.addAll(_headers())
      ..fields.addAll({
        'polybag_id': '$polybagId',
        'type': type,
        'label': label,
        'severity': severity,
        'scanned_at': scannedAt.toIso8601String(),
        if (confidence != null) 'confidence': confidence.toString(),
        if (detections != null) 'detections': jsonEncode(detections),
        if (modelName != null && modelName.trim().isNotEmpty)
          'model_name': modelName.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
    request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: image.name),
    );

    final json = await _send(request);
    return Diagnosis.fromJson(_data(json));
  }

  @override
  Future<ApiPage<RipenessScan>> fetchRipenessScans({
    int page = 1,
    int? polybagId,
    int perPage = 15,
  }) async {
    final json = await _getJson('/ripeness-scans', {
      'page': '$page',
      'per_page': '$perPage',
      if (polybagId != null) 'polybag_id': '$polybagId',
    });
    return _page(json, RipenessScan.fromJson);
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
    final extension = image.name.split('.').last.toLowerCase();
    if (extension != 'jpg' && extension != 'jpeg' && extension != 'png') {
      throw const ApiException(
        message: 'Foto harus berformat JPG atau PNG.',
        statusCode: 422,
        errors: {
          'image': ['Foto harus berformat JPG atau PNG.'],
        },
      );
    }
    final bytes = await image.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw const ApiException(
        message: 'Ukuran foto maksimal 5 MB.',
        statusCode: 422,
        errors: {
          'image': ['Ukuran foto maksimal 5 MB.'],
        },
      );
    }
    final request = http.MultipartRequest('POST', _uri('/ripeness-scans'))
      ..headers.addAll(_headers())
      ..fields.addAll({
        'polybag_id': '$polybagId',
        'counts': jsonEncode(counts),
        'scanned_at': scannedAt.toIso8601String(),
        if (detections != null) 'detections': jsonEncode(detections),
        if (modelName != null && modelName.trim().isNotEmpty)
          'model_name': modelName.trim(),
      });
    request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: image.name),
    );

    final json = await _send(request);
    return RipenessScan.fromJson(_data(json));
  }

  @override
  Future<ApiPage<Alert>> fetchAlerts({
    int page = 1,
    String status = 'active',
    String? severity,
    int perPage = 100,
  }) async {
    final json = await _getJson('/alerts', {
      'page': '$page',
      'per_page': '$perPage',
      'status': status,
      if (severity != null && severity.isNotEmpty) 'severity': severity,
    });
    return _page(json, Alert.fromJson);
  }

  @override
  Future<Alert> resolveAlert(int alertId) async {
    final json = await _requestJson('PATCH', '/alerts/$alertId/resolve');
    return Alert.fromJson(_data(json));
  }

  @override
  Future<DashboardSummary> fetchDashboardSummary() async {
    final json = await _getJson('/dashboard/summary');
    return DashboardSummary.fromJson(_data(json));
  }

  Future<Map<String, dynamic>> _getJson(
    String path, [
    Map<String, String> query = const {},
  ]) => _requestJson('GET', path, query: query);

  Future<Map<String, dynamic>> _requestJson(
    String method,
    String path, {
    Map<String, String> query = const {},
  }) async {
    final request = http.Request(method, _uri(path, query));
    request.headers.addAll(_headers());
    return _send(request);
  }

  Future<Map<String, dynamic>> _send(http.BaseRequest request) async {
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      final json = _decodeResponse(response.body, response.statusCode);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final exception = _apiException(response.statusCode, json);
        if (response.statusCode == 401) {
          await Session.clear();
          await onUnauthorized?.call();
        }
        throw exception;
      }
      return json;
    } on ApiException {
      rethrow;
    } on http.ClientException catch (error) {
      debugPrint('Berry Care API network error: $error');
      throw _networkException();
    } on SocketException catch (error) {
      debugPrint('Berry Care API socket error: $error');
      throw _networkException();
    } on TimeoutException catch (error) {
      debugPrint('Berry Care API timeout: $error');
      throw _networkException();
    }
  }

  Map<String, dynamic> _decodeResponse(String body, int statusCode) {
    if (body.isEmpty) return <String, dynamic>{};
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      if (statusCode < 200 || statusCode >= 300) {
        return <String, dynamic>{};
      }
      throw const ApiException(message: 'Respons server tidak valid.');
    }
    if (decoded is Map) return _stringMap(decoded);
    if (statusCode < 200 || statusCode >= 300) {
      return <String, dynamic>{};
    }
    throw const ApiException(message: 'Respons server tidak valid.');
  }

  ApiException _apiException(int statusCode, Map<String, dynamic> json) {
    final errorsJson = json['errors'];
    final errors = errorsJson is Map
        ? errorsJson.map((key, value) {
            final messages = value is List
                ? value.map((message) => message.toString()).toList()
                : [value.toString()];
            return MapEntry(key.toString(), messages);
          })
        : <String, List<String>>{};
    final fallback = switch (statusCode) {
      401 => 'Sesi berakhir, silakan login lagi.',
      403 => 'Akses ditolak.',
      404 => 'Data tidak ditemukan.',
      409 => 'Data bertentangan dengan kondisi server.',
      422 => 'Data yang dikirim belum sesuai.',
      >= 500 => 'Server sedang bermasalah. Coba lagi nanti.',
      _ => 'Permintaan gagal (kode $statusCode).',
    };
    final message = json['message'] is String
        ? json['message'] as String
        : fallback;
    return ApiException(
      message: message,
      statusCode: statusCode,
      errors: errors,
    );
  }

  ApiException _networkException() => const ApiException(
    message: 'Tidak dapat menghubungi server. Periksa koneksi dan coba lagi.',
    isNetworkError: true,
  );

  Map<String, String> _headers() {
    final token = Session.current?.token;
    return {
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path, [Map<String, String> query = const {}]) {
    final root = _baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$root$path')
        .replace(queryParameters: query.isEmpty ? null : query);
  }

  ApiPage<T> _page<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) convert,
  ) {
    final items = _listData(json).map(convert).toList();
    final meta = json['meta'];
    if (meta is! Map) {
      throw const ApiException(message: 'Respons server tidak valid.');
    }
    return ApiPage<T>(
      items: items,
      currentPage: _requiredInt(meta['current_page']),
      lastPage: _requiredInt(meta['last_page']),
      total: _requiredInt(meta['total']),
    );
  }

  List<Map<String, dynamic>> _listData(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! List) {
      throw const ApiException(message: 'Respons server tidak valid.');
    }
    final maps = data.whereType<Map>().toList();
    if (maps.length != data.length) {
      throw const ApiException(message: 'Respons server tidak valid.');
    }
    return maps.map(_stringMap).toList();
  }

  Map<String, dynamic> _data(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is Map) return _stringMap(data);
    throw const ApiException(message: 'Respons server tidak valid.');
  }

  Uri resolveImageUrl(String? value) {
    return resolveImageUri(value, baseUrl: _baseUri);
  }
}

Uri resolveImageUri(String? value, {Uri? baseUrl}) {
  final apiBase = baseUrl ?? Uri.parse(apiUrl);
  final uri = Uri.tryParse(value ?? '');
  if (uri == null || value == null || value.isEmpty) return apiBase;
  if (uri.hasScheme && uri.host != 'localhost' && uri.host != '127.0.0.1') {
    return uri;
  }
  final apiRoot = apiBase.replace(
    path: apiBase.path.replaceFirst(RegExp(r'/api/?$'), ''),
    query: null,
    fragment: null,
  );
  final path = uri.hasScheme ? uri.path : value;
  final normalizedPath = path.startsWith('/storage/')
      ? path
      : '/storage/${path.replaceFirst(RegExp(r'^/+'), '')}';
  return apiRoot.replace(path: normalizedPath);
}

Map<String, dynamic> _stringMap(Map<dynamic, dynamic> value) =>
    value.map((key, value) => MapEntry(key.toString(), value));

int _requiredInt(Object? value) {
  if (value is int) return value;
  if (value is num && value == value.toInt()) return value.toInt();
  final parsed = int.tryParse(value?.toString() ?? '');
  if (parsed != null) return parsed;
  throw const ApiException(message: 'Respons server tidak valid.');
}
