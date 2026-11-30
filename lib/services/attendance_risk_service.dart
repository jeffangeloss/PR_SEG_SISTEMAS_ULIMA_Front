import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ulima_plus/models/at_risk_student_model.dart';

import 'api_client.dart';
import 'limpieza_local.dart';

class AttendanceRiskService {
  AttendanceRiskService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<List<AtRiskStudent>> fetchAttendanceRisk(String sectionId) async {
    final data = await _api.getJson(
      '/attendance-risk/sections/$sectionId/attendance-risk',
    );
    final List<dynamic> rawStudents = data['students'] ?? [];
    return rawStudents
        .map((s) => AtRiskStudent.fromJson(Map<String, dynamic>.from(s as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> fetchSummary(String sectionId) async {
    return await _api.getJson(
      '/attendance-risk/sections/$sectionId/attendance-risk/summary',
    );
  }

  /// Los alumnos para el reporte (C08). La API entrega solo a los impedidos y
  /// en riesgo, con las columnas mínimas, y solo al profesor titular (C10).
  Future<List<AtRiskStudent>> fetchExport(String sectionId) async {
    final data = await _api.postJson(
      '/attendance-risk/sections/$sectionId/attendance-risk/export',
      body: {},
    );
    final List<dynamic> rawStudents = data['students'] ?? [];
    return rawStudents
        .map((s) => AtRiskStudent.fromJson(Map<String, dynamic>.from(s as Map)))
        .toList();
  }

  Future<bool> notifyStudents(String sectionId) async {
    try {
      await _api.postJson(
        '/attendance-risk/sections/$sectionId/attendance-risk/notify',
        body: {},
      );
      return true;
    } catch (e) {
      debugPrint('Error notifying students: $e');
      return false;
    }
  }

  /// Un campo CSV según RFC 4180: entre comillas si lleva coma, comillas o
  /// salto de línea, y con las comillas duplicadas.
  static String _campo(String valor) {
    if (!valor.contains(RegExp(r'[",\r\n]'))) return valor;
    return '"${valor.replaceAll('"', '""')}"';
  }

  /// Arma el CSV con las filas de la API de exportación (C08), solo con
  /// código, apellidos, nombres, porcentaje de ausencia y estado.
  Future<void> exportCsv(List<AtRiskStudent> students, String courseName, String sectionCode) async {
    final buffer = StringBuffer();
    buffer.writeln('Codigo,Apellidos,Nombres,% Ausencia,Estado');
    for (final s in students) {
      buffer.writeln(
        [
          s.code,
          s.lastName,
          s.firstName,
          s.absencePercentage?.toStringAsFixed(1) ?? '',
          s.statusLabel,
        ].map(_campo).join(','),
      );
    }

    final dir = await getTemporaryDirectory();
    final sanitizedCourse = courseName.replaceAll(RegExp(r'[^\w\s]'), '').replaceAll(' ', '_');
    final file = File('${dir.path}/Ausencias_${sanitizedCourse}_S$sectionCode.csv');
    await file.writeAsString(buffer.toString());
    try {
      await Share.shareXFiles([XFile(file.path)], text: 'Reporte de ausencias - $courseName (Seccion $sectionCode)');
    } finally {
      // C11: share_plus ya copió el archivo cuando el menú de compartir
      // vuelve. Se borran el original y la copia de cache/share_plus.
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
      await vaciarShareExport();
    }
  }
}
