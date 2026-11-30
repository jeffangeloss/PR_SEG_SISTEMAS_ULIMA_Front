// test/seguridad/detecciones_service_test.dart
//
// UNITARIA · C23, reporte de detecciones a la API (Cap. VII, R03). El
// servicio envía POST /security/detections con el tipo de amenaza y la versión
// de la app, una vez por tipo y por sesión, con la sesión si la hay. Encola lo
// que se detecta antes de que exista el almacenamiento, reenvía con la sesión
// al iniciar sesión, nunca lanza y un 401 o un 500 no borran la sesión. Sale
// por el cliente de la API con la clave pública fijada (C27).
// Archivo probado lib/services/detecciones_service.dart.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ulima_plus/services/detecciones_service.dart';
import 'package:ulima_plus/services/storage_service.dart';

const String _pinFijado = 'Dq51sWek/TRzF2hD8Y8+vsa6JXBslpUfpbiGrNoZl1A=';

class _Almacen extends StorageService {
  String? token;
  int cierres = 0;

  @override
  Future<String?> get savedToken async => token;

  @override
  Future<void> clearSession() async => cierres++;
}

/// Un cliente que anota cada petición y responde [estado].
class _Red {
  _Red([this.estado = 204]) {
    cliente = MockClient((p) async {
      peticiones.add(p);
      if (falla) throw const SocketException('sin red');
      return http.Response('', estado);
    });
  }

  final int estado;
  bool falla = false;
  final List<http.BaseRequest> peticiones = <http.BaseRequest>[];
  late final MockClient cliente;
}

Detecciones _servicio(
  _Red red, {
  bool Function()? almacenListo,
  Future<String?> Function()? token,
}) => Detecciones(
  baseUrl: 'https://10.0.2.2:8443',
  version: '2.2.0',
  crearCliente: (base, {pines = const <String>{}}) => red.cliente,
  almacenListo: almacenListo ?? () => true,
  obtenerToken: token ?? () async => null,
);

Map<String, dynamic> _cuerpo(http.BaseRequest p) =>
    jsonDecode((p as http.Request).body) as Map<String, dynamic>;

void main() {
  setUp(Get.reset);
  tearDown(Get.reset);

  test('envía POST /security/detections con tipo y versión, sin sesión', () async {
    final red = _Red();

    await _servicio(red).reportar('appIntegrity');

    final p = red.peticiones.single;
    expect(p.method, 'POST');
    expect(p.url, Uri.parse('https://10.0.2.2:8443/security/detections'));
    expect(_cuerpo(p), {'tipo': 'appIntegrity', 'version': '2.2.0'});
    expect(p.headers['Content-Type'], contains('application/json'));
    expect(p.headers.containsKey('Authorization'), isFalse);
  });

  test('con sesión envía el token', () async {
    final red = _Red();

    await _servicio(red, token: () async => 'jwt-1').reportar('appIntegrity');

    expect(red.peticiones.single.headers['Authorization'], 'Bearer jwt-1');
  });

  test('una sola vez por tipo y por sesión', () async {
    final red = _Red();
    final servicio = _servicio(red, token: () async => 'jwt-1');

    await servicio.reportar('appIntegrity');
    await servicio.reportar('appIntegrity');
    await servicio.reportar('privilegedAccess');

    expect(red.peticiones.map((p) => _cuerpo(p)['tipo']), [
      'appIntegrity',
      'privilegedAccess',
    ]);
  });

  test('un tipo desconocido no se envía', () async {
    final red = _Red();

    await _servicio(red).reportar('otraCosa');

    expect(red.peticiones, isEmpty);
  });

  test('encola lo detectado antes de que exista el almacenamiento', () async {
    final red = _Red();
    var listo = false;
    final servicio = _servicio(red, almacenListo: () => listo);

    await servicio.reportar('appIntegrity');
    expect(red.peticiones, isEmpty);

    listo = true;
    await servicio.alCargarAlmacen();

    expect(red.peticiones, hasLength(1));
    expect(_cuerpo(red.peticiones.single)['tipo'], 'appIntegrity');
  });

  test('lo detectado sin sesión se reenvía con la sesión al iniciar sesión', () async {
    final red = _Red();
    String? token;
    final servicio = _servicio(red, token: () async => token);

    await servicio.reportar('appIntegrity');
    expect(red.peticiones.single.headers.containsKey('Authorization'), isFalse);

    token = 'jwt-2';
    await servicio.alIniciarSesion();

    expect(red.peticiones, hasLength(2));
    expect(red.peticiones.last.headers['Authorization'], 'Bearer jwt-2');
    expect(_cuerpo(red.peticiones.last)['tipo'], 'appIntegrity');

    // Un segundo inicio de sesión en la misma sesión no repite el envío.
    await servicio.alIniciarSesion();
    expect(red.peticiones, hasLength(2));
  });

  test('tras cerrar sesión, la sesión siguiente vuelve a recibir el reporte', () async {
    final red = _Red();
    var token = 'jwt-1';
    final servicio = _servicio(red, token: () async => token);
    await servicio.reportar('appIntegrity');

    servicio.alCerrarSesion();
    token = 'jwt-3';
    await servicio.alIniciarSesion();

    expect(red.peticiones, hasLength(2));
    expect(red.peticiones.last.headers['Authorization'], 'Bearer jwt-3');
  });

  test('un 401 o un 500 no lanzan ni borran la sesión', () async {
    final almacen = _Almacen()..token = 'jwt-viejo';
    Get.put<StorageService>(almacen);
    for (final estado in [401, 500]) {
      final red = _Red(estado);
      final servicio = Detecciones(
        baseUrl: 'https://10.0.2.2:8443',
        version: '2.2.0',
        crearCliente: (base, {pines = const <String>{}}) => red.cliente,
      );

      await servicio.reportar('appIntegrity');

      expect(red.peticiones, hasLength(1), reason: '$estado');
    }
    expect(almacen.cierres, 0);
  });

  test('un fallo de red no lanza', () async {
    final red = _Red()..falla = true;

    await _servicio(red).reportar('appIntegrity');

    expect(red.peticiones, hasLength(1));
  });

  test('si el envío falla por la red, se reintenta al iniciar sesión', () async {
    final red = _Red()..falla = true;
    final servicio = _servicio(red, token: () async => 'jwt-1');
    await servicio.reportar('appIntegrity');

    red.falla = false;
    await servicio.alIniciarSesion();

    expect(red.peticiones, hasLength(2));
  });

  test('si el token no se puede leer, igual envía sin sesión y no lanza', () async {
    final red = _Red();

    await _servicio(red, token: () async => throw StateError('sin almacén'))
        .reportar('appIntegrity');

    expect(red.peticiones, hasLength(1));
    expect(red.peticiones.single.headers.containsKey('Authorization'), isFalse);
  });

  test('una versión inválida se envía como 0.0.0 (compilación de desarrollo)', () async {
    final red = _Red();
    final servicio = Detecciones(
      baseUrl: 'https://10.0.2.2:8443',
      version: '',
      crearCliente: (base, {pines = const <String>{}}) => red.cliente,
      almacenListo: () => true,
      obtenerToken: () async => null,
    );

    await servicio.reportar('debug');

    expect(_cuerpo(red.peticiones.single)['version'], '0.0.0');
  });

  group('sale por el cliente con la clave pública fijada (C27)', () {
    late HttpServer servidor;
    late List<String> recibidas;

    Future<void> abrir(String certificado) async {
      final contexto = SecurityContext()
        ..useCertificateChain('test/fixtures/tls/$certificado.crt')
        ..usePrivateKey('test/fixtures/tls/$certificado.key');
      servidor = await HttpServer.bindSecure('localhost', 0, contexto);
      recibidas = <String>[];
      servidor.listen((p) async {
        recibidas.add('${p.method} ${p.uri.path}');
        p.response.statusCode = 204;
        await p.response.close();
      });
    }

    tearDown(() => servidor.close(force: true));

    test('con el certificado fijado la petición llega', () async {
      await abrir('fijado');
      final servicio = Detecciones(
        baseUrl: 'https://localhost:${servidor.port}',
        version: '2.2.0',
        pines: {_pinFijado},
        almacenListo: () => true,
        obtenerToken: () async => null,
      );

      await servicio.reportar('appIntegrity');

      expect(recibidas, ['POST /security/detections']);
    });

    test('con otro certificado no llega nada y no lanza', () async {
      await abrir('otro');
      final servicio = Detecciones(
        baseUrl: 'https://localhost:${servidor.port}',
        version: '2.2.0',
        pines: {_pinFijado},
        almacenListo: () => true,
        obtenerToken: () async => null,
      );

      await servicio.reportar('appIntegrity');

      expect(recibidas, isEmpty);
    });
  });
}
