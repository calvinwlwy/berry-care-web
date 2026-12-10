import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../ai/diagnosis_detector.dart';
import '../../ai/finding_suggestion.dart';
import '../../ai/label_map.dart';
import '../../ai/photo_preparation.dart';
import '../../ai/ripeness_counts.dart';
import '../../data/berry_care_models.dart';
import '../../data/berry_care_service.dart';
import '../../helper/constant.dart';
import '../../helper/session.dart';
import '../../widget/app_widgets.dart';
import 'ripeness_scan_form.dart';

class ScanTab extends StatefulWidget {
  const ScanTab({
    required this.service,
    required this.onDiagnosisSaved,
    this.pickImage,
    this.detector,
    this.ripenessDetector,
    this.preparePhoto,
    this.loadLabelMap,
    super.key,
  });

  final BerryCareService service;
  final VoidCallback onDiagnosisSaved;
  final Future<XFile?> Function(ImageSource source)? pickImage;
  final DiagnosisDetector? detector;
  final DiagnosisDetector? ripenessDetector;
  final Future<Map<String, Object>> Function(Uint8List bytes)? preparePhoto;
  final Future<LabelMap> Function()? loadLabelMap;

  @override
  State<ScanTab> createState() => _ScanTabState();
}

class _ScanTabState extends State<ScanTab> {
  final ImagePicker _imagePicker = ImagePicker();
  late final DiagnosisDetector _detector;
  late final DiagnosisDetector _ripenessDetector;
  bool _ripenessMode = false;
  Polybag? _selectedPolybag;
  XFile? _photo;
  Uint8List? _photoBytes;
  int _photoWidth = 0;
  int _photoHeight = 0;
  List<Detection>? _detections;
  List<Detection>? _ripenessDetections;
  LabelMap? _labelMap;
  String _type = 'leaf';
  bool _loadingPolybags = true;
  bool _polybagAvailable = false;
  bool _loadingPhoto = false;
  bool _analyzing = false;
  bool _savingResult = false;
  bool _loadingModel = false;
  bool _modelUnavailable = false;
  String _modelUnavailableMessage =
      'Model AI belum terpasang. Isi temuan secara manual.';
  String? _polybagError;
  String? _photoError;
  String? _detectionError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _detector = widget.detector ?? YoloDetector();
    _ripenessDetector =
        widget.ripenessDetector ??
        YoloDetector(
          modelPath: ripenessModelAsset,
          confidenceThreshold: ripenessConfidenceThreshold,
          iouThreshold: ripenessIouThreshold,
        );
    _loadPreviousPolybag();
  }

  Future<void> _loadPreviousPolybag() async {
    setState(() {
      _loadingPolybags = true;
      _polybagError = null;
    });
    try {
      final page = await widget.service.fetchPolybags(page: 1, perPage: 1);
      if (!mounted) return;
      _polybagAvailable = page.total > 0;
      final previousId = Session.selectedPolybagId;
      if (previousId != null && _polybagAvailable) {
        _selectedPolybag = await widget.service.fetchPolybag(previousId);
      }
      if (!mounted) return;
      setState(() => _loadingPolybags = false);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _polybagError = error.message;
        _loadingPolybags = false;
      });
    }
  }

  Future<void> _openPolybagPicker() async {
    final selected = await showAppBottomSheet<Polybag>(
      context: context,
      fullHeight: true,
      builder: (_) => _PolybagPickerSheet(
        service: widget.service,
        selectedId: _selectedPolybag?.id,
      ),
    );
    if (selected == null || !mounted) return;
    Session.rememberPolybag(
      id: selected.id,
      code: selected.code,
      block: selected.block,
    );
    setState(() {
      _selectedPolybag = selected;
      _polybagError = null;
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_selectedPolybag == null) {
      setState(() => _polybagError = 'Pilih pot terlebih dahulu.');
      return;
    }
    setState(() {
      _photoError = null;
      _loadingPhoto = true;
    });
    try {
      final pickImage = widget.pickImage;
      final picked = pickImage != null
          ? await pickImage(source)
          : await _imagePicker.pickImage(source: source);
      if (picked == null || !mounted) {
        if (mounted) setState(() => _loadingPhoto = false);
        return;
      }
      final extension = picked.name.split('.').last.toLowerCase();
      if (!{'jpg', 'jpeg', 'png'}.contains(extension)) {
        throw const FormatException('Foto harus berformat JPG atau PNG.');
      }
      final sourceBytes = await picked.readAsBytes();
      final preparePhoto = widget.preparePhoto;
      final prepared = preparePhoto == null
          ? await compute<Uint8List, Map<String, Object>>(
              preparePhotoBytes,
              sourceBytes,
            )
          : await preparePhoto(sourceBytes);
      final bytes = prepared['bytes']! as Uint8List;
      final photo = XFile.fromData(
        bytes,
        name: 'temuan.jpg',
        path: 'temuan.jpg',
        mimeType: 'image/jpeg',
      );
      setState(() {
        _photo = photo;
        _photoBytes = bytes;
        _photoWidth = prepared['width']! as int;
        _photoHeight = prepared['height']! as int;
        _detections = null;
        _ripenessDetections = null;
        _labelMap = null;
        _detectionError = null;
        _saveError = null;
        _modelUnavailable = false;
        _loadingPhoto = false;
      });
      await _analyzePhoto();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _photoError = 'Foto tidak dapat dibuka. ${error.toString()}';
        _loadingPhoto = false;
      });
    }
  }

  Future<void> _analyzePhoto() async {
    if (_ripenessMode) {
      await _analyzeRipenessPhoto();
      return;
    }
    final photoBytes = _photoBytes;
    if (photoBytes == null) return;
    setState(() {
      _analyzing = true;
      _loadingModel = true;
      _detectionError = null;
      _saveError = null;
      _photoError = null;
      _modelUnavailable = false;
    });
    try {
      if (!await _detector.isAvailable().timeout(scanModelLoadTimeout)) {
        if (!mounted) return;
        final supportedPlatform =
            !kIsWeb &&
            {
              TargetPlatform.android,
              TargetPlatform.iOS,
            }.contains(defaultTargetPlatform);
        setState(() {
          _analyzing = false;
          _loadingModel = false;
          _modelUnavailable = true;
          _modelUnavailableMessage = supportedPlatform
              ? 'Model AI belum terpasang. Isi temuan secara manual.'
              : 'Pemindaian AI hanya didukung di aplikasi Android/iOS. Isi temuan secara manual.';
        });
        await _openFindingForm(aiUnavailable: true);
        return;
      }
      if (!mounted) return;
      setState(() => _loadingModel = false);
      final detections = [
        ...await _detector.detect(photoBytes).timeout(scanInferenceTimeout),
      ]..sort((a, b) => b.confidence.compareTo(a.confidence));
      final labels = await (widget.loadLabelMap?.call() ?? LabelMap.load());
      if (!mounted) return;
      setState(() {
        _detections = detections;
        _labelMap = labels;
        _analyzing = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _detectionError = _loadingModel
            ? 'Model AI terlalu lama dimuat.'
            : 'Analisis foto terlalu lama.';
        _analyzing = false;
        _loadingModel = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _detectionError = error.toString();
        _analyzing = false;
        _loadingModel = false;
      });
    }
  }

  Future<void> _analyzeRipenessPhoto() async {
    final photoBytes = _photoBytes;
    if (photoBytes == null) return;
    setState(() {
      _analyzing = true;
      _loadingModel = true;
      _detectionError = null;
      _photoError = null;
      _modelUnavailable = false;
      _ripenessDetections = null;
    });
    try {
      if (!await _ripenessDetector.isAvailable().timeout(
        scanModelLoadTimeout,
      )) {
        if (!mounted) return;
        setState(() {
          _analyzing = false;
          _loadingModel = false;
          _modelUnavailable = true;
          _modelUnavailableMessage =
              'Model kematangan belum terpasang. Isi jumlah secara manual.';
        });
        return;
      }
      if (!mounted) return;
      setState(() => _loadingModel = false);
      final detections = [
        ...await _ripenessDetector
            .detect(photoBytes)
            .timeout(scanInferenceTimeout),
      ]..sort((a, b) => b.confidence.compareTo(a.confidence));
      if (!mounted) return;
      setState(() {
        _ripenessDetections = detections;
        _analyzing = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _detectionError = _loadingModel
            ? 'Model kematangan terlalu lama dimuat.'
            : 'Estimasi kematangan terlalu lama.';
        _analyzing = false;
        _loadingModel = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _detectionError = error.toString();
        _analyzing = false;
        _loadingModel = false;
      });
    }
  }

  Future<void> _openRipenessForm() async {
    final polybag = _selectedPolybag;
    final photo = _photo;
    final photoBytes = _photoBytes;
    if (polybag == null || photo == null || photoBytes == null) return;
    final scan = await showAppBottomSheet<RipenessScan>(
      context: context,
      fullHeight: true,
      builder: (_) => RipenessScanForm(
        service: widget.service,
        polybag: polybag,
        photo: photo,
        photoBytes: photoBytes,
        imageWidth: _photoWidth,
        imageHeight: _photoHeight,
        detections: _ripenessDetections,
        modelName: _modelUnavailable || _detectionError != null
            ? null
            : ripenessModelName,
        onSaved: (_) => widget.onDiagnosisSaved(),
      ),
    );
    if (scan == null || !mounted) return;
    setState(() {
      _photo = null;
      _photoBytes = null;
      _ripenessDetections = null;
      _modelUnavailable = false;
      _detectionError = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Estimasi kematangan berhasil disimpan.')),
    );
  }

  Future<void> _saveRipenessScan(List<Detection> detections) async {
    if (_savingResult) return;
    final polybag = _selectedPolybag;
    final photo = _photo;
    if (polybag == null || photo == null) return;
    setState(() {
      _savingResult = true;
      _saveError = null;
    });
    try {
      await widget.service.createRipenessScan(
        polybagId: polybag.id,
        counts: ripenessCountsFromDetections(detections),
        scannedAt: DateTime.now().toUtc(),
        image: photo,
        detections: serializeDetections(detections),
        modelName: ripenessModelName,
      );
      if (!mounted) return;
      setState(() {
        _photo = null;
        _photoBytes = null;
        _ripenessDetections = null;
        _modelUnavailable = false;
        _detectionError = null;
        _saveError = null;
        _savingResult = false;
      });
      widget.onDiagnosisSaved();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Estimasi kematangan berhasil disimpan.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saveError = error.message;
        _savingResult = false;
      });
    }
  }

  Future<void> _saveAiDiagnosis(
    FindingSuggestion suggestion, {
    required List<Detection> detections,
    required String modelName,
  }) async {
    final polybag = _selectedPolybag;
    final photo = _photo;
    if (polybag == null || photo == null) return;
    setState(() {
      _savingResult = true;
      _saveError = null;
    });
    try {
      await widget.service.createDiagnosis(
        polybagId: polybag.id,
        type: suggestion.type,
        label: suggestion.label,
        severity: suggestion.severity,
        notes: suggestion.notes,
        scannedAt: DateTime.now().toUtc(),
        image: photo,
        confidence: suggestion.confidencePercent,
        detections: serializeDetections(detections),
        modelName: modelName,
      );
      if (!mounted) return;
      setState(() {
        _photo = null;
        _photoBytes = null;
        _detections = null;
        _labelMap = null;
        _modelUnavailable = false;
        _detectionError = null;
        _savingResult = false;
      });
      widget.onDiagnosisSaved();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Diagnosis berhasil disimpan.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saveError = error.message;
        _savingResult = false;
      });
    }
  }

  bool get _hasPendingAiResult => _ripenessMode
      ? _ripenessDetections != null
      : _detections != null && _labelMap != null;

  String _pendingResultSummary() {
    if (_ripenessMode) {
      final detections = _ripenessDetections ?? const <Detection>[];
      if (detections.isEmpty) {
        return 'Tidak ada objek kematangan terdeteksi di atas ambang.';
      }
      return ripenessCountsFromDetections(detections).entries
          .map((entry) {
            final topConfidence = detections
                .where((detection) => detection.className == entry.key)
                .map((detection) => detection.confidence)
                .reduce((first, second) => first > second ? first : second);
            return '${entry.key}: ${entry.value} • '
                '${(topConfidence * 100).toStringAsFixed(0)}%';
          })
          .join(' • ');
    }

    final detections = _detections ?? const <Detection>[];
    final labels = _labelMap;
    if (detections.isEmpty || labels == null) {
      return 'Tidak ada gejala terdeteksi oleh model. Ini bukan jaminan tanaman sehat.';
    }
    final findings = detections
        .take(4)
        .map((detection) {
          final label = labels.resolve(detection.className);
          return '${label.nameId} ${(detection.confidence * 100).toStringAsFixed(0)}%';
        })
        .join(' • ');
    final suggestion = FindingSuggestion.fromDetections(
      detections,
      labels,
      fallbackType: _type,
    );
    return '$findings • Tingkat: ${_severityLabel(suggestion.severity)}';
  }

  Future<void> _savePendingResult() async {
    if (_ripenessMode) {
      final detections = _ripenessDetections;
      if (detections != null) await _saveRipenessScan(detections);
      return;
    }
    final detections = _detections;
    final labels = _labelMap;
    if (detections == null || labels == null) return;
    await _saveAiDiagnosis(
      FindingSuggestion.fromDetections(detections, labels, fallbackType: _type),
      detections: detections,
      modelName: scanModelName,
    );
  }

  void _discardPendingResult() {
    setState(() {
      _photo = null;
      _photoBytes = null;
      _detections = null;
      _ripenessDetections = null;
      _labelMap = null;
      _saveError = null;
      _detectionError = null;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Hasil scan dihapus.')));
  }

  Future<void> _openFindingForm({
    FindingSuggestion? suggestion,
    List<Detection>? detections,
    String? modelName,
    bool aiUnavailable = false,
  }) async {
    final polybag = _selectedPolybag;
    final photo = _photo;
    final photoBytes = _photoBytes;
    if (polybag == null || photo == null || photoBytes == null) return;
    final result = await showAppBottomSheet<Diagnosis>(
      context: context,
      fullHeight: true,
      builder: (_) => FindingForm(
        service: widget.service,
        polybag: polybag,
        type: _type,
        photo: photo,
        photoBytes: photoBytes,
        suggestion: suggestion,
        detections: detections == null ? null : serializeDetections(detections),
        modelName: modelName,
        aiUnavailable: aiUnavailable,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _photo = null;
      _photoBytes = null;
      _detections = null;
      _labelMap = null;
      _modelUnavailable = false;
      _detectionError = null;
      _saveError = null;
    });
    widget.onDiagnosisSaved();
    await showAppBottomSheet<void>(
      context: context,
      fullHeight: true,
      builder: (_) => _SavedFindingSheet(diagnosis: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF14251C)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xB8000000),
                  Color(0x18000000),
                  Color(0xD9000000),
                ],
                stops: [0, 0.48, 1],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    pagePadding,
                    keyboardVisible ? space4 : space12,
                    pagePadding,
                    0,
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TEMUAN LAPANGAN',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                letterSpacing: 1.3,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: space4),
                            Text(
                              'Scan Tanaman',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!keyboardVisible)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: pagePadding),
                      child: Text(
                        _ripenessMode
                            ? 'Pilih pot, lalu ambil foto untuk estimasi kematangan.'
                            : 'Pilih jenis temuan dan pot, lalu ambil foto.',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                SizedBox(height: keyboardVisible ? space8 : space16),
                if (!keyboardVisible)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _modeChip('Penyakit', false),
                      const SizedBox(width: space8),
                      _modeChip('Kematangan', true),
                    ],
                  ),
                if (!keyboardVisible && !_ripenessMode)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _typeChip('Daun', 'leaf'),
                      const SizedBox(width: space8),
                      _typeChip('Buah', 'fruit'),
                    ],
                  ),
                SizedBox(height: keyboardVisible ? space8 : space16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _PolybagSelector(
                    polybag: _selectedPolybag,
                    loading: _loadingPolybags,
                    error: _polybagError,
                    onTap: _loadingPolybags || _hasPendingAiResult
                        ? null
                        : _openPolybagPicker,
                    onRetry: _loadPreviousPolybag,
                  ),
                ),
                if (_photoError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: space8),
                    child: Text(
                      _photoError!,
                      style: const TextStyle(color: dangerBorder, fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (_analyzing || _savingResult)
                  Padding(
                    padding: const EdgeInsets.only(top: space12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: space8),
                        Text(
                          _savingResult
                              ? 'Menyimpan hasil...'
                              : _loadingModel
                              ? 'Memuat model AI...'
                              : 'Menganalisis foto...',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                if (_modelUnavailable)
                  _ScanNotice(
                    message: _modelUnavailableMessage,
                    actionLabel: _ripenessMode
                        ? 'Isi jumlah manual'
                        : 'Isi temuan manual',
                    onAction: _ripenessMode
                        ? _openRipenessForm
                        : () => _openFindingForm(aiUnavailable: true),
                  ),
                if (_detectionError != null)
                  _ScanNotice(
                    message: _ripenessMode
                        ? 'Estimasi gagal: $_detectionError'
                        : 'Deteksi gagal: $_detectionError',
                    actionLabel: 'Coba lagi',
                    onAction: _analyzePhoto,
                    secondaryLabel: _ripenessMode
                        ? 'Isi jumlah manual'
                        : 'Isi temuan manual',
                    onSecondaryAction: _ripenessMode
                        ? _openRipenessForm
                        : () => _openFindingForm(),
                  ),
                Expanded(
                  child: Center(
                    child: _photo == null
                        ? SizedBox(
                            width: 250,
                            height: 250,
                            child: CustomPaint(
                              painter: const _TargetPainter(),
                              child: Center(
                                child: Text(
                                  _loadingPolybags
                                      ? 'Memuat daftar pot...'
                                      : _polybagError != null
                                      ? 'Daftar pot gagal dimuat'
                                      : 'Pilih pot untuk mencatat temuan',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.all(space16),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(cardRadius),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.memory(
                                    _photoBytes!,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => const EmptyPhoto(
                                      message: 'Foto tidak dapat dimuat.',
                                    ),
                                  ),
                                  if (_ripenessMode &&
                                      _ripenessDetections != null)
                                    CustomPaint(
                                      painter: _DetectionPainter(
                                        imageWidth: _photoWidth,
                                        imageHeight: _photoHeight,
                                        detections: _ripenessDetections!,
                                        labels: LabelMap(const {}),
                                      ),
                                    )
                                  else if (_detections != null &&
                                      _labelMap != null)
                                    CustomPaint(
                                      painter: _DetectionPainter(
                                        imageWidth: _photoWidth,
                                        imageHeight: _photoHeight,
                                        detections: _detections!,
                                        labels: _labelMap!,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
                if (_hasPendingAiResult)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      pagePadding,
                      space4,
                      pagePadding,
                      space8,
                    ),
                    child: AppCard(
                      padding: const EdgeInsets.all(space12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _ripenessMode
                                ? 'Hasil Scan Kematangan'
                                : 'Hasil Scan Penyakit',
                            style: const TextStyle(
                              color: inkColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: space4),
                          Text(
                            _pendingResultSummary(),
                            style: const TextStyle(
                              color: mutedColor,
                              fontSize: 11,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: space4),
                          Text(
                            _saveError == null
                                ? 'Hasil AI adalah saran, bukan diagnosis final.'
                                : 'Gagal menyimpan: $_saveError',
                            style: TextStyle(
                              color: _saveError == null
                                  ? mutedColor
                                  : dangerColor,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: space8),
                          Row(
                            children: [
                              Expanded(
                                child: AppButton(
                                  label: 'Hapus riwayat',
                                  icon: Icons.delete_outline,
                                  secondary: true,
                                  onPressed: _savingResult
                                      ? null
                                      : _discardPendingResult,
                                ),
                              ),
                              const SizedBox(width: space8),
                              Expanded(
                                child: AppButton(
                                  label: _savingResult
                                      ? 'Menyimpan...'
                                      : 'Simpan riwayat',
                                  icon: Icons.cloud_upload_outlined,
                                  onPressed: _savingResult
                                      ? null
                                      : _savePendingResult,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (!keyboardVisible && !_hasPendingAiResult)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: pagePadding),
                    child: Text(
                      'Foto dioptimalkan hingga maksimal 1600 px dan 5 MB. Hasil model AI hanya saran.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                if (!_hasPendingAiResult)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      space8,
                      24,
                      keyboardVisible ? space8 : space20,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _ScanAction(
                          icon: _photo == null
                              ? Icons.photo_library_outlined
                              : Icons.refresh,
                          label: _photo == null ? 'Galeri' : 'Foto ulang',
                          onTap:
                              _loadingPhoto ||
                                  _analyzing ||
                                  _savingResult ||
                                  !_polybagAvailable
                              ? null
                              : () => _pickPhoto(
                                  _photo == null
                                      ? ImageSource.gallery
                                      : ImageSource.camera,
                                ),
                        ),
                        InkWell(
                          key: const ValueKey('scan-shutter'),
                          onTap:
                              _loadingPhoto ||
                                  _analyzing ||
                                  _savingResult ||
                                  !_polybagAvailable
                              ? null
                              : () => _pickPhoto(ImageSource.camera),
                          borderRadius: BorderRadius.circular(cardRadius),
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              border: Border.fromBorderSide(
                                BorderSide(color: Colors.white70, width: 4),
                              ),
                            ),
                            child: _loadingPhoto
                                ? const Padding(
                                    padding: EdgeInsets.all(space16),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: primaryColor,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_outlined,
                                    color: darkGreen,
                                    size: 27,
                                  ),
                          ),
                        ),
                        if ((_ripenessMode &&
                                (_modelUnavailable ||
                                    _detectionError != null)) ||
                            (!_ripenessMode && _detections == null))
                          _ScanAction(
                            icon: Icons.description_outlined,
                            label: _ripenessMode ? 'Jumlah' : 'Isi manual',
                            onTap: _photo == null
                                ? null
                                : _ripenessMode
                                ? _openRipenessForm
                                : () => _openFindingForm(
                                    aiUnavailable: _modelUnavailable,
                                  ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _typeChip(String label, String type) => AppChip(
    label: label,
    selected: _type == type,
    selectedBackground: Colors.white,
    selectedForeground: darkGreen,
    unselectedBackground: const Color(0x33000000),
    unselectedForeground: Colors.white,
    unselectedBorder: Colors.white54,
    onSelected: (_) {
      if (_hasPendingAiResult) return;
      setState(() => _type = type);
    },
  );

  Widget _modeChip(String label, bool ripeness) => AppChip(
    label: label,
    selected: _ripenessMode == ripeness,
    selectedBackground: Colors.white,
    selectedForeground: darkGreen,
    unselectedBackground: const Color(0x33000000),
    unselectedForeground: Colors.white,
    unselectedBorder: Colors.white54,
    onSelected: (_) {
      if (_analyzing ||
          _savingResult ||
          _hasPendingAiResult ||
          _ripenessMode == ripeness) {
        return;
      }
      setState(() {
        _ripenessMode = ripeness;
        _detections = null;
        _ripenessDetections = null;
        _labelMap = null;
        _modelUnavailable = false;
        _detectionError = null;
        _saveError = null;
      });
      if (_photoBytes != null) _analyzePhoto();
    },
  );
}

class _ScanNotice extends StatelessWidget {
  const _ScanNotice({
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.secondaryLabel,
    this.onSecondaryAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(pagePadding, space8, pagePadding, 0),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: space12,
        vertical: space8,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(smallRadius),
        border: Border.all(color: Colors.white38),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: space8,
            children: [
              TextButton(
                onPressed: onAction,
                child: Text(
                  actionLabel,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              if (secondaryLabel != null)
                TextButton(
                  onPressed: onSecondaryAction,
                  child: Text(
                    secondaryLabel!,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _DetectionPainter extends CustomPainter {
  const _DetectionPainter({
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
    required this.labels,
  });

  final int imageWidth;
  final int imageHeight;
  final List<Detection> detections;
  final LabelMap labels;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageWidth <= 0 || imageHeight <= 0) return;
    final scale = math.min(size.width / imageWidth, size.height / imageHeight);
    final renderedWidth = imageWidth * scale;
    final renderedHeight = imageHeight * scale;
    final offset = Offset(
      (size.width - renderedWidth) / 2,
      (size.height - renderedHeight) / 2,
    );
    final outline = Paint()
      ..color = accentGreen
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = darkGreen.withValues(alpha: 0.88);

    for (final detection in detections) {
      final box = Rect.fromLTRB(
        offset.dx + detection.box.left * renderedWidth,
        offset.dy + detection.box.top * renderedHeight,
        offset.dx + detection.box.right * renderedWidth,
        offset.dy + detection.box.bottom * renderedHeight,
      );
      canvas.drawRect(box, outline);
      final label = labels.resolve(detection.className);
      final text = TextPainter(
        text: TextSpan(
          text:
              '${label.nameId} ${(detection.confidence * 100).toStringAsFixed(0)}%',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(0.0, size.width - 8));
      final labelOffset = Offset(
        box.left
            .clamp(0.0, math.max(0.0, size.width - text.width - space8))
            .toDouble(),
        math.max(0, box.top - text.height),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            labelOffset.dx,
            labelOffset.dy,
            text.width + space8,
            text.height + space4,
          ),
          const Radius.circular(3),
        ),
        fill,
      );
      text.paint(canvas, labelOffset + const Offset(space4, space4 / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionPainter oldDelegate) => true;
}

class _PolybagSelector extends StatelessWidget {
  const _PolybagSelector({
    required this.polybag,
    required this.loading,
    required this.error,
    required this.onTap,
    required this.onRetry,
  });

  final Polybag? polybag;
  final bool loading;
  final String? error;
  final VoidCallback? onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'POT',
          style: TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: space4),
        SizedBox(
          height: 48,
          width: double.infinity,
          child: OutlinedButton(
            key: const ValueKey('polybag-picker'),
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.black.withValues(alpha: 0.35),
              side: const BorderSide(color: Colors.white54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(smallRadius),
              ),
              padding: const EdgeInsets.symmetric(horizontal: space12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    loading
                        ? 'Memuat daftar pot...'
                        : polybag == null
                        ? 'Pilih pot'
                        : '${polybag!.code} • Blok ${polybag!.block}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (loading)
                  const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else
                  const Icon(Icons.expand_more, color: Colors.white),
              ],
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: space4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    error!,
                    style: const TextStyle(color: dangerBorder, fontSize: 11),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: const Text(
                    'Coba lagi',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PolybagPickerSheet extends StatefulWidget {
  const _PolybagPickerSheet({required this.service, required this.selectedId});

  final BerryCareService service;
  final int? selectedId;

  @override
  State<_PolybagPickerSheet> createState() => _PolybagPickerSheetState();
}

class _PolybagPickerSheetState extends State<_PolybagPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<Polybag> _polybags = [];
  int _currentPage = 1;
  int _lastPage = 1;
  int _requestGeneration = 0;
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({int page = 1, bool append = false}) async {
    final generation = ++_requestGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.service.fetchPolybags(
        page: page,
        query: _query,
        perPage: 100,
      );
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _polybags = append ? [..._polybags, ...result.items] : result.items;
        _currentPage = result.currentPage;
        _lastPage = result.lastPage;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  void _search(String query) {
    _query = query;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _load());
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<Polybag>>{};
    for (final polybag in _polybags) {
      final block = polybag.block.trim().isEmpty
          ? 'Tanpa blok'
          : 'Blok ${polybag.block}';
      groups.putIfAbsent(block, () => []).add(polybag);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(pagePadding, space12, pagePadding, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pilih Pot',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: space12),
          TextField(
            key: const ValueKey('polybag-search'),
            controller: _searchController,
            onChanged: _search,
            decoration: InputDecoration(
              hintText: 'Cari kode pot atau blok',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        _search('');
                      },
                      icon: const Icon(Icons.close),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(controlRadius),
              ),
            ),
          ),
          const SizedBox(height: space8),
          Expanded(
            child: _loading && _polybags.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: primaryColor),
                  )
                : _error != null && _polybags.isEmpty
                ? _PickerMessage(
                    message: _error!,
                    actionLabel: 'Coba lagi',
                    onAction: _load,
                  )
                : _polybags.isEmpty
                ? const _PickerMessage(
                    message:
                        'Belum ada pot. Minta admin menambahkannya di website.',
                  )
                : ListView(
                    children: [
                      for (final entry in groups.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            4,
                            space12,
                            4,
                            space4,
                          ),
                          child: Text(
                            entry.key.toUpperCase(),
                            style: const TextStyle(
                              color: mutedColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        ...entry.value.map(
                          (polybag) => Material(
                            color: Colors.transparent,
                            child: ListTile(
                              key: ValueKey('select-polybag-${polybag.id}'),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: space8,
                              ),
                              title: Text(
                                '${polybag.code} • Blok ${polybag.block}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              trailing: polybag.id == widget.selectedId
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: primaryColor,
                                    )
                                  : null,
                              onTap: () => Navigator.of(context).pop(polybag),
                            ),
                          ),
                        ),
                      ],
                      if (_error != null)
                        _PickerMessage(
                          message: _error!,
                          actionLabel: 'Coba lagi',
                          onAction: () => _load(page: _currentPage),
                        ),
                      if (_currentPage < _lastPage)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: space8),
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => _load(
                                    page: _currentPage + 1,
                                    append: true,
                                  ),
                            child: Text(
                              _loading ? 'Memuat...' : 'Muat pot lainnya',
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _PickerMessage extends StatelessWidget {
  const _PickerMessage({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(space24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: mutedColor, fontSize: 12),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: space8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}

class _ScanAction extends StatelessWidget {
  const _ScanAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? Colors.white38 : Colors.white;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 68,
        height: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: space4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetPainter extends CustomPainter {
  const _TargetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const length = 28.0;
    const radius = 23.0;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final corners = [
      [Offset(radius, 0), Offset(0, 0), Offset(0, radius)],
      [
        Offset(size.width - radius, 0),
        Offset(size.width, 0),
        Offset(size.width, radius),
      ],
      [
        Offset(0, size.height - radius),
        Offset(0, size.height),
        Offset(radius, size.height),
      ],
      [
        Offset(size.width - radius, size.height),
        Offset(size.width, size.height),
        Offset(size.width, size.height - radius),
      ],
    ];
    for (final corner in corners) {
      canvas.drawLine(corner[0], corner[1], paint);
      canvas.drawLine(corner[1], corner[2], paint);
    }
    final scanPaint = Paint()
      ..color = accentGreen
      ..strokeWidth = 2;
    final y = size.height / 2;
    canvas.drawLine(
      Offset(length, y),
      Offset(size.width - length, y),
      scanPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TargetPainter oldDelegate) => false;
}

class FindingForm extends StatefulWidget {
  const FindingForm({
    required this.service,
    required this.polybag,
    required this.type,
    required this.photo,
    this.photoBytes,
    this.suggestion,
    this.detections,
    this.modelName,
    this.aiUnavailable = false,
    super.key,
  });

  final BerryCareService service;
  final Polybag polybag;
  final String type;
  final XFile photo;
  final Uint8List? photoBytes;
  final FindingSuggestion? suggestion;
  final List<Map<String, dynamic>>? detections;
  final String? modelName;
  final bool aiUnavailable;

  @override
  State<FindingForm> createState() => _FindingFormState();
}

class _FindingFormState extends State<FindingForm> {
  final _formKey = GlobalKey<FormState>();
  final _labelController = TextEditingController();
  final _notesController = TextEditingController();
  late String _type;
  late String _severity;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.suggestion?.type ?? widget.type;
    _severity = widget.suggestion?.severity ?? 'ok';
    _labelController.text = widget.suggestion?.label ?? '';
    _notesController.text = widget.suggestion?.notes ?? '';
  }

  @override
  void dispose() {
    _labelController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final diagnosis = await widget.service.createDiagnosis(
        polybagId: widget.polybag.id,
        type: _type,
        label: _labelController.text.trim(),
        severity: _severity,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        scannedAt: DateTime.now().toUtc(),
        image: widget.photo,
        confidence: widget.suggestion?.confidencePercent,
        detections: widget.detections,
        modelName: widget.modelName,
      );
      if (!mounted) return;
      Navigator.of(context).pop(diagnosis);
    } on ApiException catch (error) {
      if (!mounted) return;
      final validationMessages = error.errors.values
          .expand((messages) => messages)
          .toSet()
          .take(3)
          .toList();
      setState(() {
        _error = validationMessages.isNotEmpty
            ? validationMessages.join('\n')
            : error.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(
      pagePadding,
      space8,
      pagePadding,
      MediaQuery.viewInsetsOf(context).bottom + space24,
    ),
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Temuan Lapangan',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      const SizedBox(height: space8),
      ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius),
        child: SizedBox(
          height: 190,
          child: widget.photoBytes == null
              ? Image.file(
                  File(widget.photo.path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
                )
              : Image.memory(
                  widget.photoBytes!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
                ),
        ),
      ),
      const SizedBox(height: space12),
      Text(
        '${widget.polybag.code} • Blok ${widget.polybag.block}',
        style: const TextStyle(color: mutedColor, fontSize: 12),
      ),
      if (widget.aiUnavailable) ...[
        const SizedBox(height: space12),
        const _FindingNotice(
          message: 'Model AI belum terpasang. Isi temuan secara manual.',
        ),
      ] else if (widget.modelName != null) ...[
        const SizedBox(height: space12),
        const _FindingNotice(
          message: 'Hasil model AI. Periksa kembali sebelum disimpan.',
        ),
      ],
      const SizedBox(height: space16),
      Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Jenis temuan',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: space8),
            Wrap(
              spacing: space8,
              children: [_typeChip('Daun', 'leaf'), _typeChip('Buah', 'fruit')],
            ),
            const SizedBox(height: space16),
            const Text(
              'Label temuan',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: space4),
            TextFormField(
              key: const ValueKey('finding-label'),
              controller: _labelController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Masukkan label temuan',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Label temuan wajib diisi.'
                  : null,
            ),
            const SizedBox(height: space16),
            const Text(
              'Tingkat',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: space8),
            Wrap(
              spacing: space8,
              runSpacing: space8,
              children: [
                _severityChip('Normal', 'ok'),
                _severityChip('Perlu Dipantau', 'watch'),
                _severityChip('Perlu Tindakan', 'action'),
              ],
            ),
            const SizedBox(height: space16),
            const Text(
              'Catatan (opsional)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: space4),
            TextField(
              controller: _notesController,
              minLines: 2,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                hintText: 'Tambahkan catatan temuan',
              ),
            ),
          ],
        ),
      ),
      if (_error != null) ...[
        const SizedBox(height: space12),
        Text(_error!, style: const TextStyle(color: dangerColor, fontSize: 12)),
      ],
      const SizedBox(height: space16),
      AppButton(
        label: _saving ? 'Menyimpan...' : 'Simpan Temuan',
        icon: Icons.cloud_upload_outlined,
        onPressed: _saving ? null : _save,
      ),
    ],
  );

  Widget _severityChip(String label, String value) => AppChip(
    label: label,
    selected: _severity == value,
    onSelected: (_) => setState(() => _severity = value),
  );

  Widget _typeChip(String label, String value) => AppChip(
    label: label,
    selected: _type == value,
    onSelected: (_) => setState(() => _type = value),
  );
}

class _FindingNotice extends StatelessWidget {
  const _FindingNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(space12),
    decoration: BoxDecoration(
      color: paleGreen,
      borderRadius: BorderRadius.circular(smallRadius),
      border: Border.all(color: lightGreen),
    ),
    child: Text(
      message,
      style: const TextStyle(color: darkGreen, fontSize: 12),
    ),
  );
}

class _SavedFindingSheet extends StatelessWidget {
  const _SavedFindingSheet({required this.diagnosis});
  final Diagnosis diagnosis;

  @override
  Widget build(BuildContext context) {
    final image = diagnosis.imageUrl ?? diagnosis.imagePath;
    final date = diagnosis.scannedAt ?? diagnosis.createdAt;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        pagePadding,
        space8,
        pagePadding,
        space24,
      ),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Temuan Tersimpan',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        const SizedBox(height: space8),
        ClipRRect(
          borderRadius: BorderRadius.circular(cardRadius),
          child: SizedBox(
            height: 210,
            child: image == null || image.isEmpty
                ? const EmptyPhoto(message: 'Tidak ada foto diagnosis.')
                : Image.network(
                    resolveImageUri(image).toString(),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const EmptyPhoto(message: 'Foto tidak dapat dimuat.'),
                  ),
          ),
        ),
        const SizedBox(height: space16),
        AppBadge(
          label: _severityLabel(diagnosis.severity).toUpperCase(),
          danger: diagnosis.severity == 'action',
        ),
        const SizedBox(height: space8),
        Text(
          diagnosis.label,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: space8),
        Text(
          '${_typeLabel(diagnosis.type)} • ${diagnosis.polybagCode ?? 'Tanpa pot'} • ${date == null ? 'Waktu tidak tersedia' : _shortDate(date)}',
          style: const TextStyle(color: mutedColor, fontSize: 12),
        ),
        if (diagnosis.confidence != null) ...[
          const SizedBox(height: space8),
          Text(
            'Keyakinan model ${diagnosis.confidence!.toStringAsFixed(1)}%',
            style: const TextStyle(
              color: primaryColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (diagnosis.notes?.trim().isNotEmpty == true) ...[
          const SizedBox(height: space16),
          AppCard(
            child: Text(
              diagnosis.notes!.trim(),
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ],
    );
  }
}

String _severityLabel(String severity) => switch (severity) {
  'ok' => 'Normal',
  'watch' => 'Perlu dipantau',
  'action' => 'Perlu tindakan',
  _ => severity,
};

String _typeLabel(String type) => switch (type) {
  'leaf' => 'Daun',
  'fruit' => 'Buah',
  _ => type,
};

String _shortDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
