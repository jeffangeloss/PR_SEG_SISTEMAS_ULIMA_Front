// test/HU26_sam/export_aviso_widget_test.dart
//
// WIDGET · C09, aviso antes de exportar (Cap. VII, R02). Al tocar «Exportar
// CSV» la pantalla pide confirmación y avisa que el archivo trae datos
// personales de estudiantes (terceros). Con «Cancelar» no se exporta nada y
// con «Exportar» se llama una sola vez al controlador.
// Archivo probado lib/pages/teacher/at_risk_students_page.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ulima_plus/models/at_risk_student_model.dart';
import 'package:ulima_plus/pages/teacher/at_risk_students_controller.dart';
import 'package:ulima_plus/pages/teacher/at_risk_students_page.dart';

AtRiskStudent _a(String code, String status) => AtRiskStudent(
  code: code,
  firstName: 'Nombre$code',
  lastName: 'Apellido$code',
  absentHours: 10,
  totalHours: 100,
  absencePercentage: 10,
  status: status,
);

class _ControladorFalso extends AtRiskStudentsController {
  int exportaciones = 0;

  @override
  Future<void> loadData(String sectionId) async {
    allStudents.value = [
      _a('1', 'impedido'),
      _a('2', 'en_riesgo'),
      _a('3', 'normal'),
    ];
    isLoading.value = false;
    loadError.value = false;
  }

  @override
  Future<void> exportCsv() async {
    exportaciones++;
  }
}

Future<_ControladorFalso> _abrir(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final ctrl = Get.put<AtRiskStudentsController>(_ControladorFalso());
  await tester.pumpWidget(
    const GetMaterialApp(
      home: AtRiskStudentsPage(
        sectionId: '42',
        courseName: 'Ingenieria de Software',
        sectionCode: '801',
        isProfesor: true,
      ),
    ),
  );
  await tester.pump();
  return ctrl as _ControladorFalso;
}

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  testWidgets('tocar Exportar CSV abre el aviso y todavía no exporta', (
    tester,
  ) async {
    final ctrl = await _abrir(tester);

    await tester.tap(find.byTooltip('Exportar CSV'));
    await tester.pumpAndSettle();

    expect(find.text('Exportar reporte'), findsOneWidget);
    expect(find.textContaining('datos personales'), findsOneWidget);
    expect(find.textContaining('2 estudiantes'), findsOneWidget);
    expect(ctrl.exportaciones, 0);
  });

  testWidgets('Cancelar cierra el aviso y no exporta', (tester) async {
    final ctrl = await _abrir(tester);

    await tester.tap(find.byTooltip('Exportar CSV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.text('Exportar reporte'), findsNothing);
    expect(ctrl.exportaciones, 0);
  });

  testWidgets('Exportar en el aviso exporta una sola vez', (tester) async {
    final ctrl = await _abrir(tester);

    await tester.tap(find.byTooltip('Exportar CSV'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Exportar'));
    await tester.pumpAndSettle();

    expect(ctrl.exportaciones, 1);
    expect(find.text('Exportar reporte'), findsNothing);
  });
}
