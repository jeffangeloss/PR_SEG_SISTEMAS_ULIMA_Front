// test/seguridad/firma_publicacion_test.dart
//
// UNITARIA · C21, firma solo con la clave de publicación (Cap. VII, R03). La
// versión de publicación no cae en la firma de depuración: sin
// android/key.properties la compilación se detiene con un mensaje. La prueba
// en ejecución es la de humo S1 (flutter build apk --release sin key.properties
// termina en BUILD FAILED). El build.gradle.kts se lee como texto.
// Archivo probado android/app/build.gradle.kts.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();
  final release = RegExp(
    r'buildTypes\s*\{\s*release\s*\{(.*?)\n        \}',
    dotAll: true,
  ).firstMatch(gradle);

  test('el bloque release existe', () {
    expect(release, isNotNull);
  });

  test('release no usa la firma de depuración ni como respaldo', () {
    final cuerpo = release!.group(1)!;
    expect(cuerpo, isNot(contains('getByName("debug")')));
    expect(cuerpo, contains('getByName("release")'));
  });

  test('sin key.properties la tarea preReleaseBuild lanza el error de C21', () {
    expect(gradle, contains('preReleaseBuild'));
    expect(gradle, contains('GradleException'));
    expect(gradle, contains('(C21)'));
    expect(gradle, contains('!hasReleaseKeystore'));
  });

  test('el keystore de depuración sigue disponible para flutter run', () {
    expect(gradle, contains('getByName("debug")'));
    expect(gradle, contains('debug.keystore'));
  });
}
