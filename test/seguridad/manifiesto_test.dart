// test/seguridad/manifiesto_test.dart
//
// UNITARIA · C13, exclusión de la copia de seguridad (Cap. VII, R02). El
// manifiesto declara android:allowBackup="false" y las reglas de extracción de
// datos excluyen todos los dominios de la copia en la nube y de la
// transferencia entre dispositivos. Los XML se leen como texto.
// Archivos probados android/app/src/main/AndroidManifest.xml y
// android/app/src/main/res/xml/data_extraction_rules.xml.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const List<String> _dominios = <String>[
  'root',
  'file',
  'database',
  'sharedpref',
  'external',
];

void main() {
  final manifiesto = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  test('el manifiesto prohíbe la copia de seguridad', () {
    expect(manifiesto, contains('android:allowBackup="false"'));
    expect(manifiesto, isNot(contains('android:allowBackup="true"')));
  });

  test('el manifiesto referencia las reglas de extracción de datos', () {
    expect(
      manifiesto,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('las reglas excluyen todos los dominios en la nube y entre equipos', () {
    final reglas = File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsStringSync();
    final nube = RegExp(
      r'<cloud-backup[^>]*>(.*?)</cloud-backup>',
      dotAll: true,
    ).firstMatch(reglas);
    final equipo = RegExp(
      r'<device-transfer[^>]*>(.*?)</device-transfer>',
      dotAll: true,
    ).firstMatch(reglas);

    expect(nube, isNotNull);
    expect(equipo, isNotNull);
    for (final bloque in [nube!.group(1)!, equipo!.group(1)!]) {
      for (final dominio in _dominios) {
        expect(bloque, contains('<exclude domain="$dominio" path="."/>'));
      }
      expect(bloque, isNot(contains('<include')));
    }
  });
}
