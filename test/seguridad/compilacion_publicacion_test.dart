// test/seguridad/compilacion_publicacion_test.dart
//
// UNITARIA · C18, compilación de publicación ofuscada (Cap. VII, R03). El
// guion scripts/seguridad/compilar_publicacion_lab.sh es el único comando que
// compila el APK tratado: exige --obfuscate y --split-debug-info, comprueba
// que la versión coincide con pubspec.yaml y que el APK no lleva los símbolos.
// La prueba fuerte es Blutter sobre el APK. El guion se lee como texto.
// Archivo probado scripts/seguridad/compilar_publicacion_lab.sh.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const ruta = 'scripts/seguridad/compilar_publicacion_lab.sh';
  final guion = File(ruta).readAsStringSync();

  test('compila release con --obfuscate y --split-debug-info', () {
    expect(guion, contains('flutter build apk --release'));
    expect(guion, contains('--obfuscate'));
    expect(guion, contains('--split-debug-info="\$SIMBOLOS_DIR"'));
  });

  test('exige API_BASE_URL, APP_VERSION y SIMBOLOS_DIR', () {
    expect(guion, contains(r'${API_BASE_URL:?}'));
    expect(guion, contains(r'${APP_VERSION:?}'));
    expect(guion, contains(r'${SIMBOLOS_DIR:?}'));
  });

  test('pasa la versión y la dirección como --dart-define', () {
    expect(guion, contains(r'--dart-define=API_BASE_URL="$API_BASE_URL"'));
    expect(guion, contains(r'--dart-define=APP_VERSION="$APP_VERSION"'));
  });

  test('comprueba que APP_VERSION coincide con el pubspec', () {
    expect(guion, contains(r'grep -q "^version: ${APP_VERSION}+" pubspec.yaml'));
  });

  test('falla si el APK lleva símbolos y usa set -euo pipefail', () {
    expect(guion, contains('set -euo pipefail'));
    expect(guion, contains(r"grep '\.symbols'"));
    expect(guion, isNot(contains(r"grep -q '\.symbols'")));
  });

  test('la sintaxis de bash es válida', () async {
    final r = await Process.run('bash', ['-n', ruta]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  });

  test('con una versión que no es la del pubspec, el guion se detiene', () async {
    // Las variables van en la propia línea y no en `environment`: en Windows,
    // `bash` puede resolverse al de WSL, que no hereda el entorno del proceso.
    final r = await Process.run('bash', [
      '-c',
      'API_BASE_URL=https://10.0.2.2:8443 APP_VERSION=0.0.1 SIMBOLOS_DIR=/tmp '
          'bash $ruta',
    ]);
    expect(r.exitCode, isNot(0));
    expect('${r.stdout}', contains('APP_VERSION no coincide con pubspec.yaml'));
  });
}
