// test/configs/registro_test.dart
//
// UNITARIA · C14, depuración fuera de la versión publicada (Cap. VII, R02).
// Fuera del modo de depuración, debugPrint no escribe nada en el registro del
// sistema (logcat). En depuración se queda como estaba. Se captura print con
// una zona y se restaura debugPrint al terminar cada caso.
// Archivos probados lib/configs/registro.dart y lib/main.dart.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ulima_plus/configs/registro.dart';

List<String> _capturar(void Function() cuerpo) {
  final impresos = <String>[];
  runZoned(
    cuerpo,
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, linea) => impresos.add(linea),
    ),
  );
  return impresos;
}

void main() {
  late DebugPrintCallback original;

  setUp(() => original = debugPrint);
  tearDown(() => debugPrint = original);

  test('en publicación debugPrint no imprime nada', () {
    silenciarRegistro(depuracion: false);

    final impresos = _capturar(() {
      debugPrint('--> MERGED! dato del usuario');
      debugPrint(null);
    });

    expect(impresos, isEmpty);
  });

  test('en depuración debugPrint sigue imprimiendo', () {
    silenciarRegistro(depuracion: true);

    final impresos = _capturar(() => debugPrint('visible'));

    expect(impresos, ['visible']);
  });

  test('main() silencia el registro con kDebugMode antes de cualquier otra cosa', () {
    final main = File('lib/main.dart').readAsStringSync();
    final cuerpo = main.substring(main.indexOf('void main() async {'));

    expect(cuerpo, contains('silenciarRegistro(depuracion: kDebugMode);'));
    expect(
      cuerpo.indexOf('silenciarRegistro'),
      lessThan(cuerpo.indexOf('WidgetsFlutterBinding.ensureInitialized()')),
    );
  });
}
