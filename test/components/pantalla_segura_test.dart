// test/components/pantalla_segura_test.dart
//
// UNITARIA · C12, bloqueo de capturas (Cap. VII, R02). El widget
// PantallaSegura activa FLAG_SECURE por el canal ulima/pantalla_segura al
// montarse y lo desactiva al desmontarse. Con dos pantallas anidadas o
// apiladas, solo se desactiva cuando sale la última. El Kotlin se lee como
// texto.
// Archivos probados lib/services/pantalla_segura.dart y
// android/app/src/main/kotlin/com/example/ulima_plus/MainActivity.kt.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulima_plus/services/pantalla_segura.dart';

const MethodChannel _canal = MethodChannel('ulima/pantalla_segura');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> llamadas;

  setUp(() {
    llamadas = <String>[];
    PantallaSeguraContador.reiniciar();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canal, (call) async {
          llamadas.add(call.method);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canal, null);
  });

  testWidgets('al montar llama a activar y al desmontar a desactivar', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PantallaSegura(child: Text('notas'))),
    );
    expect(llamadas, ['activar']);

    await tester.pumpWidget(const MaterialApp(home: Text('horario')));
    expect(llamadas, ['activar', 'desactivar']);
  });

  testWidgets('dos pantallas protegidas activan una vez y desactivan al final', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            PantallaSegura(child: Text('a')),
            PantallaSegura(child: Text('b')),
          ],
        ),
      ),
    );
    expect(llamadas, ['activar']);
    expect(PantallaSeguraContador.activas, 2);

    await tester.pumpWidget(
      const MaterialApp(
        home: Column(children: [PantallaSegura(child: Text('a'))]),
      ),
    );
    expect(llamadas, ['activar']);
    expect(PantallaSeguraContador.activas, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    expect(llamadas, ['activar', 'desactivar']);
    expect(PantallaSeguraContador.activas, 0);
  });

  testWidgets('sin implementación nativa no lanza y la pantalla se ve', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canal, null);

    await tester.pumpWidget(
      const MaterialApp(home: PantallaSegura(child: Text('notas'))),
    );

    expect(find.text('notas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('MainActivity registra el canal y usa FLAG_SECURE', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/example/ulima_plus/MainActivity.kt',
    ).readAsStringSync();

    expect(kotlin, contains('"ulima/pantalla_segura"'));
    expect(kotlin, contains('WindowManager.LayoutParams.FLAG_SECURE'));
    expect(kotlin, contains('window.addFlags'));
    expect(kotlin, contains('window.clearFlags'));
  });

  test('las cuatro pantallas con datos de terceros están envueltas', () {
    const pantallas = <String>[
      'lib/pages/teacher/at_risk_students_page.dart',
      'lib/pages/teacher/attendees_page.dart',
      'lib/pages/teacher/teacher_grade_section_page.dart',
      'lib/pages/calculadora/calculadora_page.dart',
    ];
    for (final ruta in pantallas) {
      expect(
        File(ruta).readAsStringSync(),
        contains('PantallaSegura(child: _contenido(context))'),
        reason: ruta,
      );
    }
  });
}
