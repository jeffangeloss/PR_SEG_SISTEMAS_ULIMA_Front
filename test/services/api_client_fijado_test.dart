// test/services/api_client_fijado_test.dart
//
// UNITARIA · C27, ApiClient con la clave pública fijada (Cap. VII, R04). Con
// una base https, ApiClient solo habla con un servidor cuyo certificado tenga
// un pin conocido: con el certificado fijado la petición responde, con otro
// lanza error y el servidor no atiende nada. Con una base http sigue como
// siempre. Servidor TLS real en localhost y certificados solo de prueba.
// Archivo probado lib/services/api_client.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ulima_plus/services/api_client.dart';
import 'package:ulima_plus/services/storage_service.dart';

const String _pinFijado = 'Dq51sWek/TRzF2hD8Y8+vsa6JXBslpUfpbiGrNoZl1A=';

class _AlmacenSinSesion extends StorageService {
  @override
  Future<String?> get savedToken async => null;

  @override
  Future<void> clearSession() async {}
}

Future<(HttpServer, List<String>)> _servidorTls(String certificado) async {
  final contexto = SecurityContext()
    ..useCertificateChain('test/fixtures/tls/$certificado.crt')
    ..usePrivateKey('test/fixtures/tls/$certificado.key');
  final servidor = await HttpServer.bindSecure('localhost', 0, contexto);
  final rutas = <String>[];
  servidor.listen((p) {
    rutas.add('${p.method} ${p.uri.path}');
    p.response
      ..headers.contentType = ContentType.json
      ..write('{"ok":true}')
      ..close();
  });
  return (servidor, rutas);
}

void main() {
  setUp(() {
    Get.reset();
    Get.put<StorageService>(_AlmacenSinSesion());
  });
  tearDown(Get.reset);

  test('con el certificado fijado la petición responde', () async {
    final (servidor, rutas) = await _servidorTls('fijado');
    addTearDown(() => servidor.close(force: true));
    final api = ApiClient(
      configuredBaseUrl: 'https://localhost:${servidor.port}',
      pinesSpki: {_pinFijado},
    );

    final r = await api.getJson('/auth/me');

    expect(r['ok'], isTrue);
    expect(rutas, ['GET /auth/me']);
  });

  test('con otro certificado la petición falla y el servidor no atiende nada', () async {
    final (servidor, rutas) = await _servidorTls('otro');
    addTearDown(() => servidor.close(force: true));
    final api = ApiClient(
      configuredBaseUrl: 'https://localhost:${servidor.port}',
      pinesSpki: {_pinFijado},
    );

    await expectLater(
      api.postJson('/auth/login', body: {'code': 'x', 'password': 'y'}),
      throwsA(anything),
    );
    expect(rutas, isEmpty);
  });

  test('con los pines de la API de laboratorio, un certificado ajeno no pasa', () async {
    final (servidor, rutas) = await _servidorTls('fijado');
    addTearDown(() => servidor.close(force: true));
    final api = ApiClient(configuredBaseUrl: 'https://localhost:${servidor.port}');

    await expectLater(api.getJson('/version'), throwsA(anything));
    expect(rutas, isEmpty);
  });
}
