// test/seguridad/trafico_en_claro_test.dart
//
// UNITARIA · C25, sin tráfico en claro (Cap. VII, R04). El manifiesto ya no
// declara usesCleartextTraffic="true" y apunta a una configuración de red que
// prohíbe el HTTP. Solo el código fuente de depuración permite HTTP, y solo
// hacia 10.0.2.2 y localhost, para flutter run contra el backend local. Los
// XML se leen como texto. Que Dart respete esta configuración se comprueba en
// ejecución (S1 de R04), porque dart:io no usa la pila de red de Java.
// Archivos probados android/app/src/main/AndroidManifest.xml y los
// network_security_config.xml de main y de debug.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifiesto = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();
  final principal = File(
    'android/app/src/main/res/xml/network_security_config.xml',
  ).readAsStringSync();
  final depuracion = File(
    'android/app/src/debug/res/xml/network_security_config.xml',
  ).readAsStringSync();

  test('el manifiesto no permite el tráfico en claro y usa la configuración', () {
    expect(manifiesto, isNot(contains('usesCleartextTraffic')));
    expect(
      manifiesto,
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
  });

  test('la configuración de publicación prohíbe el HTTP y no abre excepciones', () {
    expect(
      principal,
      contains('<base-config cleartextTrafficPermitted="false" />'),
    );
    expect(principal, isNot(contains('<domain-config')));
    expect(principal, isNot(contains('cleartextTrafficPermitted="true"')));
  });

  test('la de depuración solo abre HTTP hacia 10.0.2.2 y localhost', () {
    expect(
      depuracion,
      contains('<base-config cleartextTrafficPermitted="false" />'),
    );
    final dominios = RegExp(
      r'<domain includeSubdomains="false">([^<]+)</domain>',
    ).allMatches(depuracion).map((m) => m.group(1)).toList();
    expect(dominios, ['10.0.2.2', 'localhost']);
  });

  test('ni main ni depuración confían en CA del usuario ni anulan certificados', () {
    for (final xml in [principal, depuracion]) {
      expect(xml, isNot(contains('<certificates src="user"')));
      expect(xml, isNot(contains('overridePins')));
    }
  });
}
