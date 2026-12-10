import 'dart:convert';

import 'package:flutter/services.dart';

class DiseaseLabel {
  const DiseaseLabel({
    required this.nameId,
    required this.type,
    required this.severity,
    required this.recommendation,
  });

  final String nameId;
  final String? type;
  final String severity;
  final String recommendation;
}

// Verify the provisional Indonesian labels and severity mapping with literature or an agronom.
class LabelMap {
  LabelMap(Map<String, DiseaseLabel> classes)
    : _classes = {
        for (final entry in classes.entries)
          normalizeClassName(entry.key): entry.value,
      };

  final Map<String, DiseaseLabel> _classes;

  factory LabelMap.fromJsonString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('Pemetaan label model tidak valid.');
    }
    final classes = <String, DiseaseLabel>{};
    for (final entry in decoded.entries) {
      if (entry.key is! String || entry.value is! Map) {
        throw const FormatException('Pemetaan label model tidak valid.');
      }
      final value = Map<String, dynamic>.from(entry.value as Map);
      final name = value['name_id'];
      final type = value['type'];
      final severity = value['severity'];
      final recommendation = value['recommendation'];
      if (name is! String ||
          (type != 'leaf' && type != 'fruit') ||
          (severity != 'ok' && severity != 'watch' && severity != 'action') ||
          recommendation is! String) {
        throw const FormatException('Pemetaan label model tidak valid.');
      }
      classes[entry.key as String] = DiseaseLabel(
        nameId: name,
        type: type as String,
        severity: severity as String,
        recommendation: recommendation,
      );
    }
    return LabelMap(classes);
  }

  static Future<LabelMap> load({AssetBundle? bundle}) async =>
      LabelMap.fromJsonString(
        await (bundle ?? rootBundle).loadString('assets/models/label_map.json'),
      );

  DiseaseLabel resolve(String className) =>
      _classes[normalizeClassName(className)] ??
      DiseaseLabel(
        nameId: className,
        type: null,
        severity: 'watch',
        recommendation: '',
      );
}

String normalizeClassName(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'[\s_]+'), ' ');
