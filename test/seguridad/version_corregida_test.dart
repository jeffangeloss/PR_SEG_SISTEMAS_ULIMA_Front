// test/seguridad/version_corregida_test.dart
//
// UNITARIA · C17, versión corregida (Cap. VII, R02). La versión corregida
// declara una versión mayor que la vulnerable (2.1.0+1) y el aviso de versión
// la reconoce como actualización. El pubspec.yaml se lee como texto.
// Archivos probados pubspec.yaml y lib/domain/aviso_version/version_semver.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ulima_plus/domain/aviso_version/version_semver.dart';

void main() {
  final linea = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync());

  test('el pubspec declara versión y número de compilación', () {
    expect(linea, isNotNull);
  });

  test('la versión es mayor que la vulnerable 2.1.0', () {
    expect(compararVersiones(linea!.group(1)!, '2.1.0'), greaterThan(0));
  });

  test('el número de compilación es mayor que el de la vulnerable (1)', () {
    expect(int.parse(linea!.group(2)!), greaterThan(1));
  });

  test('el aviso reconoce la versión corregida como más nueva que la vulnerable', () {
    expect(compararVersiones(linea!.group(1)!, '2.1.0'), 1);
  });
}
