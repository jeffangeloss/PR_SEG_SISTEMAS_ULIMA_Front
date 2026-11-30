// test/services/cliente_api_fijado_test.dart
//
// UNITARIA · C27, fijación de la clave pública de la API (Cap. VII, R04). El
// cliente solo completa la conexión TLS si el SHA-256 de la clave pública
// (SPKI) del certificado del servidor es uno de los pines. Se prueba con un
// servidor TLS real en localhost y certificados solo de prueba
// (test/fixtures/tls/), distintos de los de la API de laboratorio. Es una
// prueba de Dart puro (test, no testWidgets) para usar el HttpClient real.
// Archivo probado lib/services/cliente_api_fijado_io.dart.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ulima_plus/services/cliente_api_fijado_io.dart';

/// Pines (SHA-256 del SPKI en base64) que calculó openssl al generar los
/// certificados de prueba:
///   openssl pkey -in X.key -pubout -outform der | openssl dgst -sha256 -binary | openssl base64
const String _pinFijado = 'Dq51sWek/TRzF2hD8Y8+vsa6JXBslpUfpbiGrNoZl1A=';
const String _pinOtro = 'F48YbiQ30PMIt0sDWoagNKlJS1LorDi6Ug4jQnQzJek=';
const String _pinRsa = 'TCgXT5IAcRVuN6thuJV3x3z3ogAeR+EGP/djezmA+hs=';

Uint8List _derDelPem(String ruta) {
  final pem = File(ruta).readAsStringSync();
  final cuerpo = pem
      .replaceAll(RegExp(r'-----[A-Z ]+-----'), '')
      .replaceAll(RegExp(r'\s'), '');
  return base64.decode(cuerpo);
}

/// Un servidor HTTPS en localhost con el certificado de prueba [nombre], que
/// cuenta las peticiones que llegan a atenderse.
class _Servidor {
  _Servidor._(this.http, this.puerto);

  final HttpServer http;
  final int puerto;
  int atendidas = 0;

  Uri get base => Uri.parse('https://localhost:$puerto');

  static Future<_Servidor> abrir(String nombre) async {
    final contexto = SecurityContext()
      ..useCertificateChain('test/fixtures/tls/$nombre.crt')
      ..usePrivateKey('test/fixtures/tls/$nombre.key');
    final servidor = await HttpServer.bindSecure('localhost', 0, contexto);
    final s = _Servidor._(servidor, servidor.port);
    servidor.listen((peticion) {
      s.atendidas++;
      peticion.response
        ..statusCode = 200
        ..write('ok')
        ..close();
    });
    return s;
  }

  Future<void> cerrar() => http.close(force: true);
}

void main() {
  group('spkiDeDer', () {
    test('coincide con el pin que calcula openssl (EC P-256)', () {
      expect(pinSpki(_derDelPem('test/fixtures/tls/fijado.crt')), _pinFijado);
      expect(pinSpki(_derDelPem('test/fixtures/tls/otro.crt')), _pinOtro);
    });

    test('coincide con el pin que calcula openssl (RSA 2048)', () {
      expect(pinSpki(_derDelPem('test/fixtures/tls/rsa.crt')), _pinRsa);
    });

    test('un DER truncado lanza FormatException', () {
      final der = _derDelPem('test/fixtures/tls/fijado.crt');
      expect(
        () => spkiDeDer(Uint8List.sublistView(der, 0, 40)),
        throwsFormatException,
      );
    });
  });

  group('pinesSpkiApi', () {
    test('trae los dos pines de la API de laboratorio, principal y respaldo', () {
      expect(pinesSpkiApi, {
        'u7AmiVSQ4FKWO0Hx657hdpCcvtKIzCxI/10dFTevB1E=',
        'fi7orzWMdyB3MhckLvKZF/N+5+82fZ2E5E/nLWdmOWM=',
      });
    });
  });

  group('crearClienteApi con un servidor TLS local', () {
    late _Servidor servidor;
    late http.Client cliente;

    tearDown(() async {
      cliente.close();
      await servidor.cerrar();
    });

    test('un servidor con el certificado fijado responde 200', () async {
      servidor = await _Servidor.abrir('fijado');
      cliente = crearClienteApi(servidor.base, pines: {_pinFijado});

      final r = await cliente.get(servidor.base.resolve('/auth/me'));

      expect(r.statusCode, 200);
      expect(r.body, 'ok');
      expect(servidor.atendidas, 1);
    });

    test('con el pin de respaldo en el conjunto también conecta', () async {
      servidor = await _Servidor.abrir('fijado');
      cliente = crearClienteApi(
        servidor.base,
        pines: {'pin-de-respaldo-que-no-se-despliega=', _pinFijado},
      );

      final r = await cliente.get(servidor.base);

      expect(r.statusCode, 200);
    });

    test('con otro certificado lanza HandshakeException y no llega ninguna petición', () async {
      servidor = await _Servidor.abrir('otro');
      cliente = crearClienteApi(servidor.base, pines: {_pinFijado});

      await expectLater(
        cliente.get(servidor.base.resolve('/auth/login')),
        throwsA(anyOf(isA<HandshakeException>(), isA<http.ClientException>())),
      );
      expect(servidor.atendidas, 0);
    });

    test('con un pin que no es el del certificado no conecta', () async {
      // withTrustedRoots:false, así que las CA del sistema no cuentan: solo
      // pasa un certificado cuyo pin está en el conjunto.
      servidor = await _Servidor.abrir('fijado');
      cliente = crearClienteApi(servidor.base, pines: {_pinOtro});

      await expectLater(
        cliente.get(servidor.base),
        throwsA(anyOf(isA<HandshakeException>(), isA<http.ClientException>())),
      );
      expect(servidor.atendidas, 0);
    });

    test('el mismo certificado en otro host no pasa (la base fija el host)', () async {
      servidor = await _Servidor.abrir('fijado');
      // El certificado es válido para 127.0.0.1 y localhost, pero el cliente
      // se creó para la base «localhost» y esta petición va a 127.0.0.1.
      cliente = crearClienteApi(servidor.base, pines: {_pinFijado});

      await expectLater(
        cliente.get(Uri.parse('https://127.0.0.1:${servidor.puerto}/')),
        throwsA(anyOf(isA<HandshakeException>(), isA<http.ClientException>())),
      );
      expect(servidor.atendidas, 0);
    });

    test('un certificado RSA fijado también conecta', () async {
      servidor = await _Servidor.abrir('rsa');
      cliente = crearClienteApi(servidor.base, pines: {_pinRsa});

      final r = await cliente.get(servidor.base);

      expect(r.statusCode, 200);
    });
  });

  test('con una base http devuelve el cliente de siempre y conecta', () async {
    final servidor = await HttpServer.bind('localhost', 0);
    servidor.listen((p) {
      p.response
        ..write('claro')
        ..close();
    });
    final base = Uri.parse('http://localhost:${servidor.port}');
    final cliente = crearClienteApi(base);

    final r = await cliente.get(base);

    expect(r.body, 'claro');
    cliente.close();
    await servidor.close(force: true);
  });
}
