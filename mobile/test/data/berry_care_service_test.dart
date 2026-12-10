import 'dart:convert';
import 'dart:io';

import 'package:berry_care_mobile/data/berry_care_service.dart';
import 'package:berry_care_mobile/helper/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('parses paginated polybag responses and sends bearer token', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.url.path, '/api/polybags');
        expect(request.url.queryParameters['page'], '2');
        expect(request.url.queryParameters['q'], 'pot');
        expect(request.headers['authorization'], 'Bearer test-token');
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 5, 'code': 'POT-05', 'block': 'A', 'is_active': true},
            ],
            'meta': {'current_page': 2, 'last_page': 4, 'total': 31},
          }),
          200,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    final result = await service.fetchPolybags(page: 2, query: 'pot');
    expect(result.items.single.code, 'POT-05');
    expect(result.currentPage, 2);
    expect(result.lastPage, 4);
    expect(result.total, 31);
    expect(result.hasNextPage, isTrue);
    await Session.clear();
  });

  for (final status in [401, 403, 404, 409, 422]) {
    test('maps HTTP $status responses to ApiException', () async {
      await _startSession();
      var sessionExpired = false;
      final service =
          ApiService(
              client: MockClient(
                (_) async => http.Response(
                  jsonEncode({
                    'message': 'Server message',
                    'errors': {
                      'label': ['Label wajib diisi.'],
                    },
                  }),
                  status,
                ),
              ),
              baseUrl: 'http://example.test/api',
            )
            ..onUnauthorized = () async {
              sessionExpired = true;
            };

      await expectLater(
        service.fetchDashboardSummary(),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', status)
              .having((error) => error.message, 'message', 'Server message')
              .having(
                (error) => error.firstErrorFor('label'),
                'field error',
                'Label wajib diisi.',
              ),
        ),
      );
      expect(sessionExpired, status == 401);
      if (status == 401) expect(Session.current, isNull);
    });
  }

  test('maps non-JSON unauthorized responses and clears the session', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient(
        (_) async => http.Response('<html>Unauthenticated</html>', 401),
      ),
      baseUrl: 'http://example.test/api',
    );

    await expectLater(
      service.fetchBlocks(),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 401)
            .having(
              (error) => error.message,
              'message',
              'Sesi berakhir, silakan login lagi.',
            ),
      ),
    );
    expect(Session.current, isNull);
  });

  test('maps transport failures to a network ApiException', () async {
    final service = ApiService(
      client: MockClient((_) async => throw http.ClientException('offline')),
      baseUrl: 'http://example.test/api',
    );

    await expectLater(
      service.fetchBlocks(),
      throwsA(
        isA<ApiException>()
            .having((error) => error.isNetworkError, 'network error', isTrue)
            .having((error) => error.statusCode, 'statusCode', isNull),
      ),
    );
  });

  test('fetches polybag detail and paginated readings', () async {
    final service = ApiService(
      client: MockClient((request) async {
        if (request.url.path == '/api/polybags/5') {
          return http.Response(
            '{"data":{"id":5,"code":"POT-05","block":"A","status":"optimal","latest_reading":{"id":7,"polybag_id":5,"soil_moisture":61,"nitrogen":4,"phosphorus":3,"potassium":5,"recorded_at":"2026-11-25T10:00:00Z"}}}',
            200,
          );
        }
        expect(request.url.path, '/api/polybags/5/readings');
        expect(request.url.queryParameters['page'], '2');
        expect(request.url.queryParameters['per_page'], '100');
        expect(request.url.queryParameters['from'], isNotNull);
        return http.Response(
          '{"data":[{"id":8,"polybag_id":5,"soil_moisture":64,"nitrogen":4,"phosphorus":3,"potassium":5,"recorded_at":"2026-11-26T10:00:00Z"}],"meta":{"current_page":2,"last_page":3,"total":205}}',
          200,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    final polybag = await service.fetchPolybag(5);
    expect(polybag.latestReading?.soilMoisture, 61);
    final readings = await service.fetchReadings(
      5,
      page: 2,
      from: DateTime.utc(2026, 11, 19),
    );
    expect(readings.items.single.soilMoisture, 64);
    expect(readings.currentPage, 2);
    expect(readings.lastPage, 3);
    expect(readings.total, 205);
  });

  test('parses blocks, nullable climate, and diagnosis responses', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/blocks')) {
          return http.Response(
            jsonEncode({
              'data': [
                {'block': 'A', 'polybags_count': 3},
              ],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/climate/latest')) {
          return http.Response('{"data":null}', 200);
        }
        if (request.url.path.endsWith('/dashboard/summary')) {
          return http.Response(
            '{"data":{"active_polybags":12,"polybags_by_status":{"optimal":8,"deficient":2,"unknown":2},"active_alerts_by_severity":{"critical":1,"warning":2,"info":0},"latest_climate":{"id":2,"temperature":21.4,"humidity":84,"recorded_at":"2026-11-26T10:00:00Z"},"diagnoses_today":3,"average_soil_moisture_last_7_days":[{"date":"2026-11-26","average_soil_moisture":61.5}]}}',
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 20,
                'polybag_id': 5,
                'polybag_code': 'POT-05',
                'type': 'leaf',
                'label': 'Daun menguning',
                'confidence': null,
                'severity': 'watch',
                'kategori_label': 'Bagian tanaman: Daun',
                'recommendation': null,
                'is_ai_assisted': false,
                'image_path': 'diagnoses/photo.jpg',
                'image_url': 'http://localhost/storage/diagnoses/photo.jpg',
              },
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
          }),
          200,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    expect((await service.fetchBlocks()).single.polybagsCount, 3);
    expect(await service.fetchLatestClimate(), isNull);
    final diagnoses = await service.fetchDiagnoses(type: 'leaf');
    expect(diagnoses.items.single.polybagCode, 'POT-05');
    expect(diagnoses.items.single.confidence, isNull);
    expect(diagnoses.items.single.categoryLabel, 'Bagian tanaman: Daun');
    expect(diagnoses.items.single.isAiAssisted, isFalse);
    expect(
      service.resolveImageUrl(diagnoses.items.single.imageUrl).toString(),
      'http://example.test/storage/diagnoses/photo.jpg',
    );
    final summary = await service.fetchDashboardSummary();
    expect(summary.activePolybags, 12);
    expect(summary.activeAlertsBySeverity['critical'], 1);
    expect(summary.averageSoilMoisture, 61.5);
    final climateService = ApiService(
      client: MockClient(
        (_) async => http.Response(
          '{"data":{"id":2,"temperature":21.4,"humidity":84,"recorded_at":"2026-11-26T10:00:00Z"}}',
          200,
        ),
      ),
      baseUrl: 'http://example.test/api',
    );
    expect((await climateService.fetchLatestClimate())?.humidity, 84);
    await Session.clear();
  });

  test('fetches active alerts with pagination', () async {
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.url.path, '/api/alerts');
        expect(request.url.queryParameters['status'], 'active');
        expect(request.url.queryParameters['per_page'], '100');
        return http.Response(
          '{"data":[{"id":9,"polybag_id":5,"polybag_code":"POT-05","type":"sensor","severity":"warning","message":"Periksa pot","status":"active","created_at":"2026-11-26T10:00:00Z"}],"meta":{"current_page":1,"last_page":2,"total":101}}',
          200,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    final result = await service.fetchAlerts();
    expect(result.items.single.polybagCode, 'POT-05');
    expect(result.items.single.message, 'Periksa pot');
    expect(result.hasNextPage, isTrue);
  });

  test('resolves an alert with PATCH', () async {
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/alerts/9/resolve');
        return http.Response(
          '{"data":{"id":9,"severity":"warning","message":"resolved","status":"resolved"}}',
          200,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    expect((await service.resolveAlert(9)).status, 'resolved');
  });

  test('sends multipart finding data without synthetic confidence', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/diagnoses');
        expect(request.headers['authorization'], 'Bearer test-token');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data; boundary='),
        );
        expect(request.body, contains('name="polybag_id"'));
        expect(request.body, contains('\r\n\r\n5\r\n'));
        expect(request.body, contains('name="label"'));
        expect(request.body, contains('\r\n\r\nTemuan\r\n'));
        expect(request.body, isNot(contains('name="confidence"')));
        expect(request.body, contains('filename="berry-care-leaf.jpg"'));
        return http.Response(
          '{"data":{"id":11,"polybag_id":5,"polybag_code":"POT-05","type":"leaf","label":"Temuan","severity":"ok","confidence":null}}',
          201,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    final imageFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}berry-care-leaf.jpg',
    );
    await imageFile.writeAsBytes([1, 2, 3]);
    final diagnosis = await service.createDiagnosis(
      polybagId: 5,
      type: 'leaf',
      label: 'Temuan',
      severity: 'ok',
      notes: null,
      scannedAt: DateTime.utc(2026, 1, 1),
      image: XFile(imageFile.path),
    );

    expect(diagnosis.label, 'Temuan');
    await imageFile.delete();
    await Session.clear();
  });

  test('sends and parses optional YOLO finding metadata', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.body, contains('name="confidence"'));
        expect(request.body, contains('\r\n\r\n91.25\r\n'));
        expect(request.body, contains('name="detections"'));
        expect(request.body, contains('"label":"Gray Mold"'));
        expect(request.body, contains('"box":[0.1,0.2,0.6,0.8]'));
        expect(request.body, contains('name="model_name"'));
        return http.Response(
          '{"data":{"id":12,"polybag_id":5,"type":"fruit","label":"Kapang Kelabu","confidence":91.25,"severity":"action","detections":[{"label":"Gray Mold","confidence":91.25,"box":[0.1,0.2,0.6,0.8]}],"model_name":"strawberry_yolo.tflite","kategori_label":"Infeksi Jamur","recommendation":"Singkirkan bagian berjamur.","is_ai_assisted":true}}',
          201,
        );
      }),
      baseUrl: 'http://example.test/api',
    );
    final imageFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}berry-care-yolo.jpg',
    );
    await imageFile.writeAsBytes([1, 2, 3]);
    final diagnosis = await service.createDiagnosis(
      polybagId: 5,
      type: 'fruit',
      label: 'Kapang Kelabu',
      severity: 'action',
      notes: null,
      scannedAt: DateTime.utc(2026, 1, 1),
      image: XFile(imageFile.path),
      confidence: 91.25,
      detections: [
        {
          'label': 'Gray Mold',
          'confidence': 91.25,
          'box': [0.1, 0.2, 0.6, 0.8],
        },
      ],
      modelName: 'strawberry_yolo.tflite',
    );

    expect(diagnosis.detections?.single['label'], 'Gray Mold');
    expect(diagnosis.modelName, 'strawberry_yolo.tflite');
    expect(diagnosis.categoryLabel, 'Infeksi Jamur');
    expect(diagnosis.recommendation, 'Singkirkan bagian berjamur.');
    expect(diagnosis.isAiAssisted, isTrue);
    await imageFile.delete();
    await Session.clear();
  });

  test('fetches paginated ripeness scans with optional pot filter', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.url.path, '/api/ripeness-scans');
        expect(request.url.queryParameters['page'], '2');
        expect(request.url.queryParameters['per_page'], '10');
        expect(request.url.queryParameters['polybag_id'], '5');
        expect(request.headers['authorization'], 'Bearer test-token');
        return http.Response(
          '{"data":[{"id":7,"polybag_id":5,"polybag_code":"POT-05","counts":{"Ripe":2},"detections":[],"model_name":"strawberry_ripeness.tflite","is_ai_assisted":true}],"meta":{"current_page":2,"last_page":3,"total":21}}',
          200,
        );
      }),
      baseUrl: 'http://example.test/api',
    );

    final page = await service.fetchRipenessScans(
      page: 2,
      polybagId: 5,
      perPage: 10,
    );
    expect(page.items.single.counts, {'Ripe': 2});
    expect(page.items.single.polybagCode, 'POT-05');
    expect(page.items.single.isAiAssisted, isTrue);
    expect(page.hasNextPage, isTrue);
    await Session.clear();
  });

  test('sends ripeness counts and detections as multipart JSON', () async {
    await _startSession();
    final service = ApiService(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/ripeness-scans');
        expect(request.headers['authorization'], 'Bearer test-token');
        expect(request.body, contains('name="counts"'));
        expect(request.body, contains('{"Ripe":2,"Unripe":1}'));
        expect(request.body, contains('name="detections"'));
        expect(request.body, contains('"box":[0.1,0.2,0.6,0.8]'));
        expect(request.body, contains('name="model_name"'));
        return http.Response(
          '{"data":{"id":8,"polybag_id":5,"polybag_code":"POT-05","counts":{"Ripe":2,"Unripe":1},"detections":[{"label":"Ripe","confidence":82,"box":[0.1,0.2,0.6,0.8]}],"model_name":"strawberry_ripeness.tflite","is_ai_assisted":true}}',
          201,
        );
      }),
      baseUrl: 'http://example.test/api',
    );
    final imageFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}berry-care-ripeness.jpg',
    );
    await imageFile.writeAsBytes([1, 2, 3]);

    final scan = await service.createRipenessScan(
      polybagId: 5,
      counts: const {'Ripe': 2, 'Unripe': 1},
      scannedAt: DateTime.utc(2026, 1, 1),
      image: XFile(imageFile.path),
      detections: const [
        {
          'label': 'Ripe',
          'confidence': 82,
          'box': [0.1, 0.2, 0.6, 0.8],
        },
      ],
      modelName: 'strawberry_ripeness.tflite',
    );

    expect(scan.counts['Ripe'], 2);
    expect(scan.detections?.single['label'], 'Ripe');
    await imageFile.delete();
    await Session.clear();
  });
}

Future<void> _startSession() => Session.start(
  const SessionUser(
    id: 1,
    name: 'Test User',
    email: 'test@example.test',
    role: 'petani',
    token: 'test-token',
  ),
  remember: false,
);
