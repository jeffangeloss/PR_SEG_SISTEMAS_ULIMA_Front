// test/HU26_sam/export_titular_widget_test.dart
//
// WIDGET · C10, exportación solo para el titular (Cap. VII, R02). El botón
// «Exportar CSV» aparece al profesor titular y no al jefe de práctica, que ve
// la lista pero no exporta.
// Archivo probado lib/pages/teacher/at_risk_students_page.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ulima_plus/models/at_risk_student_model.dart';
import 'package:ulima_plus/pages/teacher/at_risk_students_controller.dart';
import 'package:ulima_plus/pages/teacher/at_risk_students_page.dart';

class _ControladorFalso extends AtRiskStudentsController {
  @override
  Future<void> loadData(String sectionId) async {
    allStudents.value = [
      AtRiskStudent(
        code: '1',
        firstName: 'Ana',
        lastName: 'Paz',
        absentHours: 40,
        totalHours: 100,
        absencePercentage: 40,
        status: 'impedido',
      ),
    ];
    isLoading.value = false;
    loadError.value = false;
    setSortMode(SortMode.absenceDesc);
  }
}

Future<void> _abrir(WidgetTester tester, {required bool esTitular}) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  Get.put<AtRiskStudentsController>(_ControladorFalso());
  await tester.pumpWidget(
    GetMaterialApp(
      home: AtRiskStudentsPage(
        sectionId: '42',
        courseName: 'Ingenieria de Software',
        sectionCode: '801',
        isProfesor: esTitular,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  testWidgets('el profesor titular ve Exportar CSV', (tester) async {
    await _abrir(tester, esTitular: true);

    expect(find.byTooltip('Exportar CSV'), findsOneWidget);
    expect(find.byTooltip('Notificar alumnos en riesgo'), findsOneWidget);
  });

  testWidgets('el jefe de práctica no ve Exportar CSV, pero sí la lista', (
    tester,
  ) async {
    await _abrir(tester, esTitular: false);

    expect(find.byTooltip('Exportar CSV'), findsNothing);
    expect(find.byTooltip('Notificar alumnos en riesgo'), findsNothing);
    expect(find.text('Ana Paz'), findsOneWidget);
  });
}
