// test/HU26_sam/export_controller_test.dart
//
// UNITARIA · C08, el controlador exporta con lo que entrega la API de
// exportación y no con la lista completa de la pantalla.
// Archivo probado lib/pages/teacher/at_risk_students_controller.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ulima_plus/models/at_risk_student_model.dart';
import 'package:ulima_plus/pages/teacher/at_risk_students_controller.dart';
import 'package:ulima_plus/services/attendance_risk_service.dart';

AtRiskStudent _a(String code, String status) => AtRiskStudent(
  code: code,
  firstName: 'N$code',
  lastName: 'A$code',
  absentHours: 0,
  totalHours: 0,
  absencePercentage: 10,
  status: status,
);

class _ServicioFalso extends AttendanceRiskService {
  _ServicioFalso({this.fallaExportacion = false}) : super();

  final bool fallaExportacion;
  final List<String> llamadas = <String>[];
  List<AtRiskStudent>? exportadas;

  @override
  Future<List<AtRiskStudent>> fetchAttendanceRisk(String sectionId) async {
    llamadas.add('listado:$sectionId');
    return [_a('1', 'impedido'), _a('2', 'normal'), _a('3', 'normal')];
  }

  @override
  Future<List<AtRiskStudent>> fetchExport(String sectionId) async {
    llamadas.add('export:$sectionId');
    if (fallaExportacion) throw StateError('403');
    return [_a('1', 'impedido')];
  }

  @override
  Future<void> exportCsv(
    List<AtRiskStudent> students,
    String courseName,
    String sectionCode,
  ) async {
    llamadas.add('csv');
    exportadas = students;
  }
}

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  test('exporta las filas de la API y no las 3 de la pantalla', () async {
    final servicio = _ServicioFalso();
    final ctrl = AtRiskStudentsController(service: servicio);
    await ctrl.loadData('42');
    expect(ctrl.allStudents, hasLength(3));

    await ctrl.exportCsv();

    expect(servicio.llamadas, ['listado:42', 'export:42', 'csv']);
    expect(servicio.exportadas!.map((s) => s.code), ['1']);
  });

  testWidgets('si la API rechaza la exportación no arma ni comparte el CSV', (
    tester,
  ) async {
    await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
    final servicio = _ServicioFalso(fallaExportacion: true);
    final ctrl = AtRiskStudentsController(service: servicio);
    await ctrl.loadData('42');

    await ctrl.exportCsv();
    await tester.pump();

    expect(servicio.llamadas, ['listado:42', 'export:42']);
    expect(servicio.exportadas, isNull);
    expect(find.text('No se pudo exportar el reporte'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
