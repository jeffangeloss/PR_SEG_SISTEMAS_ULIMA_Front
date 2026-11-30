// test/seguridad/procedimiento_c28_test.dart
//
// UNITARIA · C28, prueba con proxy de interceptación por versión (Cap. VII,
// R04). El procedimiento vive en docs/seguridad/C28_prueba_proxy.md y se corre
// a mano con cada versión. Esta prueba comprueba que el documento existe y
// trae lo que se necesita para repetirlo: los dos oyentes de Burp, las cuatro
// ejecuciones, el registro por versión y las pruebas automáticas de C27.
// Archivo probado docs/seguridad/C28_prueba_proxy.md.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final doc = File('docs/seguridad/C28_prueba_proxy.md').readAsStringSync();

  test('describe los dos oyentes de Burp', () {
    expect(doc, contains('192.168.56.102:8080'));
    expect(doc, contains('192.168.56.102:8081'));
    expect(doc, contains('invisible'));
  });

  test('trae las cuatro ejecuciones', () {
    for (final id in ['E-1', 'E-2', 'E-3', 'E-4']) {
      expect(doc, contains(id), reason: id);
    }
    expect(doc, contains('APK de control'));
    expect(doc, contains('sin C27'));
  });

  test('pide las pruebas automáticas de C27 y el registro por versión', () {
    expect(doc, contains('flutter test test/services/cliente_api_fijado_test.dart'));
    expect(doc, contains('flutter test test/services/api_client_fijado_test.dart'));
    expect(doc, contains('Registro por versión'));
  });

  test('exige comprobar que la app siguió viva y filtrar los registros por hora', () {
    expect(doc, contains('pidof com.example.ulima_plus'));
    expect(doc, contains('--since'));
  });
}
