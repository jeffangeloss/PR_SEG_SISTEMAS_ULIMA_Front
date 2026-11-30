// test/HU02_jeff/clear_session_claves_test.dart
//
// UNITARIA · C11, claves del usuario que sobreviven al cierre de sesión
// (Cap. VII, R02, 6.3.6). Con un StorageService real y shared_preferences
// cargado con todas las claves por usuario, clearSession no deja ninguna. Las
// preferencias de interfaz (variante del splash, versión pospuesta) no son del
// usuario y se conservan.
// Archivo probado lib/services/storage_service.dart.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulima_plus/services/storage_service.dart';

void main() {
  const preferenciasDeInterfaz = <String, Object>{
    'splash_ultima_variante': 'ensamble',
    'aviso_version_pospuesta': '2.3.0',
  };

  test('clearSession no deja ninguna clave por usuario', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ...preferenciasDeInterfaz,
      'session_career_id': 3,
      'session_setup_complete': true,
      'session_statuses_v2': '{"c1":1}',
      'user_setups_v1': '{"20990003":{"career_id":3}}',
      'user_statuses_v1': '{"20990003":{"c1":1}}',
      'currentStudentId': '20990003',
      'notas_estudiante_20990003': '[{"id":"c1"}]',
      'notas_estudiante_20990010': '[{"id":"c2"}]',
    });
    FlutterSecureStorage.setMockInitialValues({'session_token': 'jwt'});
    final almacen = await StorageService().init();

    await almacen.clearSession();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), unorderedEquals(preferenciasDeInterfaz.keys));
    expect(prefs.getString('splash_ultima_variante'), 'ensamble');
    expect(prefs.getString('aviso_version_pospuesta'), '2.3.0');
  });

  group('session_code en almacenamiento seguro', () {
    const seguro = FlutterSecureStorage();

    test('saveCode no escribe session_code en las preferencias', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final almacen = await StorageService().init();

      await almacen.saveCode('20990003');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('session_code'), isFalse);
      expect(prefs.getKeys(), isEmpty);
      expect(await seguro.read(key: 'session_code'), '20990003');
      expect(await almacen.savedCode, '20990003');
    });

    test('init migra el session_code de una instalación 2.1.0', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'session_code': '20990003',
        ...preferenciasDeInterfaz,
      });
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      final almacen = await StorageService().init();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('session_code'), isFalse);
      expect(await seguro.read(key: 'session_code'), '20990003');
      expect(await almacen.savedCode, '20990003');
      expect(prefs.getString('splash_ultima_variante'), 'ensamble');
    });

    test('clearSession borra el session_code del almacenamiento seguro', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        'session_code': '20990003',
        'session_token': 'jwt',
      });
      final almacen = await StorageService().init();

      await almacen.clearSession();

      expect(await seguro.read(key: 'session_code'), isNull);
      expect(await almacen.savedCode, isNull);
      expect(await almacen.savedToken, isNull);
    });
  });
}
