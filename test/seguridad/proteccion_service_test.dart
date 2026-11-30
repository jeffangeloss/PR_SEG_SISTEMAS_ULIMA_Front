// test/seguridad/proteccion_service_test.dart
//
// UNITARIA · C19, protección en tiempo de ejecución con freeRASP (Cap. VII,
// R03). El servicio arranca freeRASP en Android con el paquete de la app y el
// hash del certificado de publicación, y cada amenaza que detecta la manda a
// la API (C23) con su tipo. Solo reporta: no cierra la app. Con un reportero
// falso y un arranque falso, sin el plugin nativo.
// Archivo probado lib/services/proteccion_service.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:freerasp/freerasp.dart';
import 'package:ulima_plus/services/proteccion_service.dart';

/// El hash SHA-256 del certificado de publicación del laboratorio, en base64.
const String _hashEsperado = 'w8DUkXeoNV3KkYcUu76byaDJDstauBQ19Fe5fEa1HCo=';

void main() {
  late List<String> reportes;
  TalsecConfig? config;
  ThreatCallback? callback;
  var arranques = 0;

  ProteccionService servicio({
    bool esAndroid = true,
    bool esRelease = true,
    Future<void> Function(TalsecConfig, ThreatCallback)? iniciar,
  }) => ProteccionService(
    reportar: (tipo) async => reportes.add(tipo),
    esAndroid: esAndroid,
    esRelease: esRelease,
    iniciarTalsec:
        iniciar ??
        (c, cb) async {
          arranques++;
          config = c;
          callback = cb;
        },
  );

  setUp(() {
    reportes = <String>[];
    config = null;
    callback = null;
    arranques = 0;
  });

  test('arranca freeRASP con el paquete de la app y el hash de publicación', () async {
    await servicio().iniciar();

    expect(arranques, 1);
    final android = config!.androidConfig!;
    expect(android.packageName, 'com.example.ulima_plus');
    expect(android.signingCertHashes, [_hashEsperado]);
    expect(hashCertificadoPublicacion, _hashEsperado);
    expect(config!.isProd, isTrue);
    expect(config!.watcherMail, isNotEmpty);
  });

  test('no cierra la app: killOnBypass queda en false', () async {
    await servicio().iniciar();

    expect(config!.killOnBypass, isFalse);
  });

  test('fuera de release, isProd es false', () async {
    await servicio(esRelease: false).iniciar();

    expect(config!.isProd, isFalse);
  });

  test('cada amenaza se reporta con su tipo', () async {
    await servicio().iniciar();
    final cb = callback!;

    cb.onAppIntegrity!();
    cb.onPrivilegedAccess!();
    cb.onSimulator!();
    cb.onDebug!();
    cb.onHooks!();
    cb.onObfuscationIssues!();
    cb.onUnofficialStore!();
    await Future<void>.delayed(Duration.zero);

    expect(reportes, [
      'appIntegrity',
      'privilegedAccess',
      'simulator',
      'debug',
      'hooks',
      'obfuscationIssues',
      'unofficialStore',
    ]);
  });

  test('las amenazas que no son de R03 no se reportan', () async {
    await servicio().iniciar();

    expect(callback!.onScreenshot, isNull);
    expect(callback!.onDevMode, isNull);
    expect(callback!.onADBEnabled, isNull);
    expect(callback!.onMalware, isNull);
  });

  test('en una plataforma que no es Android no arranca', () async {
    await servicio(esAndroid: false).iniciar();

    expect(arranques, 0);
  });

  test('si el arranque falla, iniciar no lanza', () async {
    await servicio(
      iniciar: (c, cb) async => throw StateError('sin plugin nativo'),
    ).iniciar();
  });

  test('main() inicia la protección después de ensureInitialized', () {
    final main = File('lib/main.dart').readAsStringSync();
    final cuerpo = main.substring(main.indexOf('void main() async {'));

    expect(cuerpo, contains('ProteccionService().iniciar()'));
    expect(
      cuerpo.indexOf('ProteccionService().iniciar()'),
      greaterThan(cuerpo.indexOf('WidgetsFlutterBinding.ensureInitialized()')),
    );
  });
}
