import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:berry_care_mobile/ai/diagnosis_detector.dart';
import 'package:berry_care_mobile/ai/label_map.dart';
import 'package:berry_care_mobile/ai/photo_preparation.dart';
import 'package:berry_care_mobile/data/berry_care_models.dart';
import 'package:berry_care_mobile/data/berry_care_service.dart';
import 'package:berry_care_mobile/helper/session.dart';
import 'package:berry_care_mobile/helper/constant.dart';
import 'package:berry_care_mobile/main.dart';
import 'package:berry_care_mobile/screens/auth/register.dart';
import 'package:berry_care_mobile/screens/history_detail.dart';
import 'package:berry_care_mobile/screens/home.dart';
import 'package:berry_care_mobile/screens/tabs/scan_tab.dart';
import 'package:berry_care_mobile/widget/diagnosis_photo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_berry_care_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Session.clear();
  });

  testWidgets('login screen is shown when there is no remembered session', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang kembali'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Ingat perangkat ini di kebun'), findsNothing);
      final hints = find
          .byType(TextField)
          .evaluate()
          .map((element) => (element.widget as TextField).decoration?.hintText)
          .toList();
      expect(hints, ['Masukkan email', 'Masukkan password']);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('registration fields show helpful placeholders', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Register()));

    final hints = find
        .byType(TextField)
        .evaluate()
        .map((element) => (element.widget as TextField).decoration?.hintText)
        .toList();
    expect(hints, [
      'Masukkan nama lengkap',
      'Masukkan email',
      'Minimal 8 karakter',
      'Ulangi password',
    ]);
  });

  testWidgets('home and pots show real-data empty states', (tester) async {
    await _startSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Home(skipSessionCheck: true, service: FakeBerryCareService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Belum ada data iklim'), findsOneWidget);
    expect(find.text('Cuaca lokal'), findsNothing);
    expect(find.text('Lembang 21°C'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tab-status-pot')));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada pot.'), findsOneWidget);
    await Session.clear();
  });

  testWidgets('home shows actual ripeness summary and history segment', (
    tester,
  ) async {
    await _startSession();
    final service = FakeBerryCareService()
      ..summary = const DashboardSummary(
        activePolybags: 1,
        polybagsByStatus: {},
        activeAlertsBySeverity: {},
        latestClimate: null,
        diagnosesToday: 0,
        soilMoistureAverages: [],
        ripenessSummary: RipenessSummary(polybagCount: 1, counts: {'Ripe': 2}),
      )
      ..ripenessScans = ApiPage(
        items: [
          RipenessScan(
            id: 9,
            polybagId: 5,
            polybagCode: 'POT-05',
            counts: const {'Ripe': 2},
            detections: null,
            modelName: null,
            imagePath: null,
            imageUrl: null,
            scannedAt: DateTime(2026, 11, 29),
            createdAt: DateTime(2026, 11, 29),
            isAiAssisted: false,
          ),
        ],
        currentPage: 1,
        lastPage: 1,
        total: 1,
      );
    await tester.pumpWidget(
      MaterialApp(home: Home(skipSessionCheck: true, service: service)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Estimasi kematangan'), findsOneWidget);
    expect(find.text('Ripe'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tab-riwayat')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kematangan'));
    await tester.pumpAndSettle();
    expect(find.text('POT-05'), findsOneWidget);
    expect(find.text('Ripe: 2'), findsOneWidget);
    await Session.clear();
  });

  testWidgets('scan picker groups and selects pots returned by API', (
    tester,
  ) async {
    await _startSession();
    final service = FakeBerryCareService()
      ..polybags = ApiPage(
        items: [_polybag()],
        currentPage: 1,
        lastPage: 1,
        total: 1,
      );
    await tester.pumpWidget(
      MaterialApp(home: Home(skipSessionCheck: true, service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('polybag-picker')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('polybag-search')),
      'POT-05',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(service.lastPolybagQuery, 'POT-05');
    expect(find.text('BLOK A'), findsOneWidget);
    expect(find.text('POT-05 • Blok A'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('select-polybag-5')));
    await tester.pumpAndSettle();
    expect(find.text('POT-05 • Blok A'), findsOneWidget);
    expect(Session.selectedPolybagId, 5);
    await Session.clear();
  });

  testWidgets('cancelled photo selection does not open finding form', (
    tester,
  ) async {
    await _startSession();
    final service = FakeBerryCareService()
      ..polybags = ApiPage(
        items: [_polybag()],
        currentPage: 1,
        lastPage: 1,
        total: 1,
      );
    var pickerCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScanTab(
            service: service,
            onDiagnosisSaved: () {},
            pickImage: (_) async {
              pickerCalls++;
              return null;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('polybag-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('select-polybag-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeri'));
    await tester.pumpAndSettle();

    expect(pickerCalls, 1);
    expect(find.text('Temuan Lapangan'), findsNothing);
    expect(service.createDiagnosisCalls, 0);
    await Session.clear();
  });

  testWidgets('scan previews AI result before saving diagnosis', (
    tester,
  ) async {
    final detector = _FakeDetector(
      detections: const [
        Detection(
          className: 'Leaf Spot',
          confidence: 0.54,
          box: Rect.fromLTRB(0.1, 0.2, 0.5, 0.6),
        ),
        Detection(
          className: 'Gray Mold',
          confidence: 0.91,
          box: Rect.fromLTRB(0.2, 0.3, 0.8, 0.9),
        ),
      ],
    );
    final service = await _openScanWithPhoto(tester, detector);

    expect(service.createDiagnosisCalls, 0);
    expect(find.text('Hasil Scan Penyakit'), findsOneWidget);
    expect(find.textContaining('Kapang Kelabu (Botrytis) 91%'), findsOneWidget);
    expect(find.text('Hapus riwayat'), findsOneWidget);
    expect(find.text('Simpan riwayat'), findsOneWidget);
    expect(find.byKey(const ValueKey('finding-label')), findsNothing);

    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createDiagnosisCalls, 1);
    expect(service.lastDiagnosisLabel, 'Kapang Kelabu (Botrytis)');
    expect(service.lastDiagnosisType, 'fruit');
    expect(service.lastDiagnosisSeverity, 'action');
    expect(service.lastDiagnosisNotes, contains('keyakinan tertinggi 91.0%'));
    expect(service.lastDiagnosisConfidence, closeTo(91, 0.001));
    expect(service.lastDiagnosisScannedAt?.isUtc, isTrue);
    expect(service.lastDiagnosisDetections?.length, 2);
    expect(service.lastDiagnosisDetections?.first['label'], 'Gray Mold');
    expect(service.lastDiagnosisModelName, 'strawberry_yolo.tflite');
    expect(service.lastDiagnosisImageName, 'temuan.jpg');
    await Session.clear();
  });

  testWidgets('scan previews empty disease result and saves on request', (
    tester,
  ) async {
    final service = await _openScanWithPhoto(tester, _FakeDetector());
    expect(service.createDiagnosisCalls, 0);
    expect(find.text('Hasil Scan Penyakit'), findsOneWidget);
    expect(
      find.textContaining(
        'Tidak ada gejala terdeteksi oleh model. Ini bukan jaminan tanaman sehat.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createDiagnosisCalls, 1);
    expect(service.lastDiagnosisLabel, 'Sehat / Tidak Terdeteksi Penyakit');
    expect(service.lastDiagnosisSeverity, 'ok');
    expect(service.lastDiagnosisConfidence, isNull);
    expect(service.lastDiagnosisDetections, isEmpty);
    await Session.clear();
  });

  testWidgets('scan keeps disease preview when save fails and allows retry', (
    tester,
  ) async {
    final service = await _openScanWithPhoto(
      tester,
      _FakeDetector(
        detections: const [
          Detection(
            className: 'Gray Mold',
            confidence: 0.81,
            box: Rect.fromLTRB(0.1, 0.1, 0.8, 0.8),
          ),
        ],
      ),
    );
    service.diagnosisFailure = const ApiException(
      message: 'Koneksi gagal.',
      statusCode: 0,
    );
    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createDiagnosisCalls, 0);
    expect(
      find.textContaining('Gagal menyimpan: Koneksi gagal.'),
      findsOneWidget,
    );
    expect(find.text('Hasil Scan Penyakit'), findsOneWidget);

    service.diagnosisFailure = null;
    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createDiagnosisCalls, 1);
    expect(find.text('Hasil Scan Penyakit'), findsNothing);
    await Session.clear();
  });

  testWidgets('scan discards pending disease result without saving', (
    tester,
  ) async {
    final service = await _openScanWithPhoto(
      tester,
      _FakeDetector(
        detections: const [
          Detection(
            className: 'Gray Mold',
            confidence: 0.81,
            box: Rect.fromLTRB(0.1, 0.1, 0.8, 0.8),
          ),
        ],
      ),
    );
    expect(service.createDiagnosisCalls, 0);
    expect(find.text('Hapus riwayat'), findsOneWidget);
    await tester.tap(find.text('Hapus riwayat'));
    await tester.pumpAndSettle();
    expect(service.createDiagnosisCalls, 0);
    expect(find.text('Hasil Scan Penyakit'), findsNothing);
    expect(find.byKey(const ValueKey('finding-label')), findsNothing);
    await Session.clear();
  });

  testWidgets('scan falls back to the manual form when model is unavailable', (
    tester,
  ) async {
    await _openScanWithPhoto(tester, _FakeDetector(available: false));

    expect(
      find.text('Model AI belum terpasang. Isi temuan secara manual.'),
      findsNWidgets(2),
    );
    expect(find.byKey(const ValueKey('finding-label')), findsOneWidget);
    await Session.clear();
  });

  testWidgets('scan reports inference errors and can retry', (tester) async {
    final detector = _FakeDetector(failure: Exception('simulasi gagal'));
    final service = await _openScanWithPhoto(tester, detector);

    expect(find.textContaining('Deteksi gagal:'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    for (var index = 0; index < 10; index++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(detector.detectCalls, 2);
    expect(service.createDiagnosisCalls, 0);
    expect(find.text('Hasil Scan Penyakit'), findsOneWidget);
    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createDiagnosisCalls, 1);
    expect(find.text('Simpan hasil deteksi'), findsNothing);
    await Session.clear();
  });

  testWidgets('ripeness scan previews detections before saving', (
    tester,
  ) async {
    final detector = _FakeDetector(
      detections: const [
        Detection(
          className: 'Ripe',
          confidence: 0.81,
          box: Rect.fromLTRB(0.1, 0.2, 0.7, 0.8),
        ),
      ],
    );
    final service = await _openScanWithPhoto(
      tester,
      _FakeDetector(),
      ripenessDetector: detector,
      initialRipenessMode: true,
    );
    expect(detector.detectCalls, 1);
    expect(service.createRipenessScanCalls, 0);
    expect(find.text('Hasil Scan Kematangan'), findsOneWidget);
    expect(find.textContaining('Ripe: 1'), findsOneWidget);
    expect(find.text('Hapus riwayat'), findsOneWidget);
    expect(find.text('Simpan riwayat'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createRipenessScanCalls, 1);
    expect(service.lastRipenessPolybagId, 5);
    expect(service.lastRipenessCounts, {'Ripe': 1});
    expect(service.lastRipenessDetections?.single['label'], 'Ripe');
    expect(service.lastRipenessModelName, 'strawberry_ripeness.tflite');
    await Session.clear();
  });

  testWidgets('ripeness scan previews empty result and saves on request', (
    tester,
  ) async {
    final detector = _FakeDetector();
    final service = await _openScanWithPhoto(
      tester,
      _FakeDetector(),
      ripenessDetector: detector,
      initialRipenessMode: true,
    );
    expect(service.createRipenessScanCalls, 0);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Hasil Scan Kematangan'), findsOneWidget);
    expect(
      find.textContaining('Tidak ada objek kematangan terdeteksi'),
      findsOneWidget,
    );
    await tester.tap(find.text('Simpan riwayat'));
    await tester.pumpAndSettle();
    expect(service.createRipenessScanCalls, 1);
    expect(service.lastRipenessCounts, isEmpty);
    expect(service.lastRipenessDetections, isEmpty);
    expect(service.lastRipenessModelName, 'strawberry_ripeness.tflite');
    await Session.clear();
  });

  testWidgets('ripeness scan discards pending result without saving', (
    tester,
  ) async {
    final service = await _openScanWithPhoto(
      tester,
      _FakeDetector(),
      ripenessDetector: _FakeDetector(
        detections: const [
          Detection(
            className: 'Ripe',
            confidence: 0.81,
            box: Rect.fromLTRB(0.1, 0.2, 0.7, 0.8),
          ),
        ],
      ),
      initialRipenessMode: true,
    );
    expect(service.createRipenessScanCalls, 0);
    await tester.tap(find.text('Hapus riwayat'));
    await tester.pumpAndSettle();
    expect(service.createRipenessScanCalls, 0);
    expect(find.text('Hasil Scan Kematangan'), findsNothing);
    await Session.clear();
  });

  testWidgets('ripeness scan falls back to editable manual counts', (
    tester,
  ) async {
    final service = await _openScanWithPhoto(
      tester,
      _FakeDetector(),
      ripenessDetector: _FakeDetector(available: false),
      initialRipenessMode: true,
    );
    service.createdRipenessScan = const RipenessScan(
      id: 22,
      polybagId: 5,
      polybagCode: 'POT-05',
      counts: {'Matang': 2},
      detections: null,
      modelName: null,
      imagePath: null,
      imageUrl: null,
      scannedAt: null,
      createdAt: null,
      isAiAssisted: false,
    );

    expect(
      find.text('Model kematangan belum terpasang. Isi jumlah secara manual.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Isi jumlah manual'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Matang');
    await tester.enterText(fields.at(1), '2');
    await tester.tap(find.text('Simpan Estimasi'));
    await tester.pumpAndSettle();
    expect(service.lastRipenessCounts, {'Matang': 2});
    expect(service.lastRipenessModelName, isNull);
    expect(service.createRipenessScanCalls, 1);
    await Session.clear();
  });

  testWidgets('scan stops waiting when inference times out', (tester) async {
    final detector = _FakeDetector(
      pendingDetections: Completer<List<Detection>>(),
    );
    await _openScanWithPhoto(tester, detector);

    expect(find.text('Menganalisis foto...'), findsOneWidget);
    await tester.pump(scanInferenceTimeout + const Duration(seconds: 1));
    await tester.pump();

    expect(find.textContaining('Analisis foto terlalu lama.'), findsOneWidget);
    expect(find.text('Menganalisis foto...'), findsNothing);
    expect(find.text('Isi temuan manual'), findsOneWidget);
    await Session.clear();
  });

  testWidgets('finding form rejects an empty label', (tester) async {
    await _startSession();
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = FakeBerryCareService();
    final imageFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}berry-care-finding.png',
    );
    await tester.runAsync(
      () => imageFile.writeAsBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lMwAAAAASUVORK5CYII=',
        ),
      ),
    );
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FindingForm(
              service: service,
              polybag: _polybag(),
              type: 'leaf',
              photo: XFile(imageFile.path),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan Temuan'));
      await tester.pumpAndSettle();
      expect(find.text('Label temuan wajib diisi.'), findsOneWidget);
      expect(service.createDiagnosisCalls, 0);
    } finally {
      await tester.runAsync(() async {
        if (await imageFile.exists()) await imageFile.delete();
      });
      await Session.clear();
    }
  });

  testWidgets('finding form shows the server validation reason', (
    tester,
  ) async {
    await _startSession();
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final service = FakeBerryCareService()
      ..diagnosisFailure = const ApiException(
        message: 'Data yang diberikan tidak valid.',
        statusCode: 422,
        errors: {
          'detections.0.box.0': ['Koordinat kotak harus 0 sampai 1.'],
        },
      );
    final imageFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}berry-care-validation.png',
    );
    await tester.runAsync(
      () => imageFile.writeAsBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/lMwAAAAASUVORK5CYII=',
        ),
      ),
    );
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FindingForm(
              service: service,
              polybag: _polybag(),
              type: 'fruit',
              photo: XFile(imageFile.path),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('finding-label')),
        'Embun tepung',
      );
      await tester.tap(find.text('Simpan Temuan'));
      await tester.pumpAndSettle();

      expect(find.text('Koordinat kotak harus 0 sampai 1.'), findsOneWidget);
      expect(find.text('Data yang diberikan tidak valid.'), findsNothing);
    } finally {
      await tester.runAsync(() async {
        if (await imageFile.exists()) await imageFile.delete();
      });
      await Session.clear();
    }
  });

  testWidgets('scan picker shows empty and failed states', (tester) async {
    await _startSession();
    final emptyService = FakeBerryCareService();
    await tester.pumpWidget(
      MaterialApp(home: Home(skipSessionCheck: true, service: emptyService)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-scan')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<InkWell>(find.byKey(const ValueKey('scan-shutter'))).onTap,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('polybag-picker')));
    await tester.pumpAndSettle();
    expect(
      find.text('Belum ada pot. Minta admin menambahkannya di website.'),
      findsOneWidget,
    );

    Navigator.of(tester.element(find.text('Pilih Pot'))).pop();
    await tester.pumpAndSettle();
    final failedService = FakeBerryCareService()
      ..polybagFailure = const ApiException(message: 'Server sedang offline.');
    await tester.pumpWidget(
      MaterialApp(
        home: Home(
          key: const ValueKey('failed-polybag-picker'),
          skipSessionCheck: true,
          service: failedService,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('polybag-picker')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Server sedang offline.'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Coba lagi'),
      ),
      findsOneWidget,
    );
    await Session.clear();
  });

  testWidgets('scan requires a selected pot before opening camera or gallery', (
    tester,
  ) async {
    await _startSession();
    final service = FakeBerryCareService()
      ..polybags = ApiPage(
        items: [_polybag()],
        currentPage: 1,
        lastPage: 1,
        total: 1,
      );
    await tester.pumpWidget(
      MaterialApp(home: Home(skipSessionCheck: true, service: service)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galeri'));
    await tester.pump();
    expect(find.text('Pilih pot terlebih dahulu.'), findsOneWidget);
    await Session.clear();
  });

  testWidgets('history and profile contain no sample placeholders', (
    tester,
  ) async {
    await _startSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Home(skipSessionCheck: true, service: FakeBerryCareService()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('tab-riwayat')));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada riwayat diagnosis.'), findsOneWidget);
    expect(find.text('Terakhir sinkron'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('tab-profil')));
    await tester.pumpAndSettle();
    expect(find.text('Asep Petani'), findsOneWidget);
    expect(find.text('ID 1'), findsOneWidget);
    expect(find.text('Informasi Penugasan'), findsNothing);
    expect(find.text('Perangkat Lapangan'), findsNothing);
    expect(find.text('Data contoh'), findsNothing);
    await Session.clear();
  });

  testWidgets('diagnosis detail shows category, source, and recommendation', (
    tester,
  ) async {
    final diagnosis = Diagnosis(
      id: 21,
      polybagId: 5,
      polybagCode: 'POT-05',
      type: 'fruit',
      label: 'Embun Tepung pada Buah',
      confidence: 76.3,
      severity: 'watch',
      notes: 'Terdeteksi 2 indikasi.',
      imagePath: null,
      imageUrl: null,
      scannedAt: DateTime(2026, 12, 9),
      createdAt: DateTime(2026, 12, 9),
      modelName: 'strawberry_yolo.tflite',
      categoryLabel: 'Infeksi Jamur',
      recommendation: 'Pisahkan buah yang terdampak.',
      isAiAssisted: true,
    );
    await tester.pumpWidget(
      MaterialApp(home: HistoryDetail(diagnosis: diagnosis)),
    );

    expect(find.text('Saran AI (Disimpan Pengguna)'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Infeksi Jamur'), findsOneWidget);
    expect(find.text('Rekomendasi Tindakan Awal'), findsOneWidget);
    expect(find.text('Pisahkan buah yang terdampak.'), findsOneWidget);
  });

  testWidgets('diagnosis photo overlays only valid saved detections', (
    tester,
  ) async {
    final png = Uint8List.fromList(
      img.encodePng(img.Image(width: 4, height: 3)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiagnosisPhoto(
            imageUrl: 'test://diagnosis',
            imageProvider: MemoryImage(png),
            labels: Future.value(
              LabelMap.fromJsonString(
                File('assets/models/label_map.json').readAsStringSync(),
              ),
            ),
            detections: [
              {
                'label': 'Gray Mold',
                'confidence': 76.3,
                'box': [0.1, 0.2, 0.8, 0.9],
              },
              {
                'label': 'Invalid',
                'confidence': 50,
                'box': [0.1, 0.2, 1.2, 0.9],
              },
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('diagnosis-detection-overlay')),
      findsOneWidget,
    );
  });

  testWidgets('home, pots, and history show API failures with retry', (
    tester,
  ) async {
    await _startSession();

    await tester.pumpWidget(
      MaterialApp(
        home: Home(
          key: const ValueKey('summary-failure'),
          skipSessionCheck: true,
          service: FakeBerryCareService()
            ..summaryFailure = const ApiException(
              message: 'Ringkasan gagal dimuat.',
            ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ringkasan gagal dimuat.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Home(
          key: const ValueKey('pots-failure'),
          skipSessionCheck: true,
          service: FakeBerryCareService()
            ..polybagFailure = const ApiException(message: 'Pot gagal dimuat.'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-status-pot')));
    await tester.pumpAndSettle();
    expect(find.text('Pot gagal dimuat.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Home(
          key: const ValueKey('history-failure'),
          skipSessionCheck: true,
          service: FakeBerryCareService()
            ..diagnosisFailure = const ApiException(
              message: 'Riwayat gagal dimuat.',
            ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-riwayat')));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat gagal dimuat.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await Session.clear();
  });

  test('legacy dummy data source is removed', () {
    expect(File('lib/data/dummy_data.dart').existsSync(), isFalse);
    final libFiles = Directory('lib').listSync(recursive: true);
    final dartFiles = libFiles.whereType<File>().where(
      (file) => file.path.endsWith('.dart'),
    );
    for (final file in dartFiles) {
      expect(file.readAsStringSync(), isNot(contains('dummy_data.dart')));
    }
  });
}

Future<void> _startSession() => Session.start(
  const SessionUser(
    id: 1,
    name: 'Asep Petani',
    email: 'asep@example.test',
    role: 'petani',
    token: 'test-token',
  ),
  remember: false,
);

Polybag _polybag() => const Polybag(
  id: 5,
  code: 'POT-05',
  block: 'A',
  location: 'Baris 1',
  isActive: true,
  status: 'optimal',
  violations: [],
  latestReading: null,
);

Future<FakeBerryCareService> _openScanWithPhoto(
  WidgetTester tester,
  DiagnosisDetector detector, {
  DiagnosisDetector? ripenessDetector,
  bool initialRipenessMode = false,
}) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final service = FakeBerryCareService()
    ..polybags = ApiPage(
      items: [_polybag()],
      currentPage: 1,
      lastPage: 1,
      total: 1,
    )
    ..createdDiagnosis = Diagnosis(
      id: 99,
      polybagId: 5,
      polybagCode: 'POT-05',
      type: 'leaf',
      label: 'Hasil model',
      confidence: 80,
      severity: 'watch',
      notes: null,
      imagePath: null,
      imageUrl: null,
      scannedAt: DateTime(2026),
      createdAt: DateTime(2026),
    );
  final pngBytes = img.encodePng(img.Image(width: 2, height: 2));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ScanTab(
          service: service,
          detector: detector,
          ripenessDetector: ripenessDetector,
          preparePhoto: (bytes) async => preparePhotoBytes(bytes),
          loadLabelMap: () async => LabelMap.fromJsonString(
            File('assets/models/label_map.json').readAsStringSync(),
          ),
          onDiagnosisSaved: () {},
          pickImage: (_) async => XFile.fromData(
            pngBytes,
            path:
                '${Directory.systemTemp.path}${Platform.pathSeparator}berry-care-scan.png',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('polybag-picker')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('select-polybag-5')));
  await tester.pumpAndSettle();
  if (initialRipenessMode) {
    await tester.tap(find.text('Kematangan'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Galeri'));
  for (var index = 0; index < 10; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return service;
}

class _FakeDetector implements DiagnosisDetector {
  _FakeDetector({
    this.available = true,
    this.detections = const [],
    this.failure,
    this.pendingDetections,
  });

  final bool available;
  final List<Detection> detections;
  final Object? failure;
  final Completer<List<Detection>>? pendingDetections;
  int detectCalls = 0;
  int availabilityCalls = 0;

  @override
  Future<bool> isAvailable() async {
    availabilityCalls++;
    return available;
  }

  @override
  Future<List<Detection>> detect(Uint8List imageBytes) async {
    detectCalls++;
    if (failure != null && detectCalls == 1) throw failure!;
    if (pendingDetections != null) return pendingDetections!.future;
    return detections;
  }
}
