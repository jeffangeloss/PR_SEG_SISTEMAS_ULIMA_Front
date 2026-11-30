// test/seguridad/revision_version_test.dart
//
// UNITARIA · C16, revisión de cada versión (Cap. VII, R02). El guion
// tool/seguridad/revision_version.sh es la prueba de cada versión y no tiene
// prueba propia que lo ejecute, porque necesita un APK y un dispositivo. Aquí
// se comprueba que existe, que su sintaxis es válida y que trae los chequeos
// que fija el plan.
// Archivo probado tool/seguridad/revision_version.sh.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const ruta = 'tool/seguridad/revision_version.sh';

  test('el guion existe, empieza con shebang y evita la conversión de rutas', () {
    final texto = File(ruta).readAsStringSync();
    expect(texto, startsWith('#!/usr/bin/env bash'));
    expect(texto, contains('export MSYS_NO_PATHCONV=1'));
  });

  test('la sintaxis de bash es válida', () async {
    final r = await Process.run('bash', ['-n', ruta]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('trae los chequeos estáticos y dinámicos de R02', () {
    final texto = File(ruta).readAsStringSync();
    for (final chequeo in [
      'allowBackup',
      'dataExtractionRules',
      'debuggable',
      'CN=Android Debug',
      'logcat -d -s flutter',
      'backup -f',
      'shared_prefs',
      'user_setups_v1',
      'cache',
    ]) {
      expect(texto, contains(chequeo), reason: chequeo);
    }
  });

  test('sin APK ni variables termina con error de uso', () async {
    final r = await Process.run('bash', [ruta]);
    expect(r.exitCode, isNot(0));
  });
}
