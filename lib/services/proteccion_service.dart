// lib/services/proteccion_service.dart
// C19 (Cap. VII, R03). Protección en tiempo de ejecución con freeRASP. Detecta
// que la app corre con otra firma (appIntegrity), en un equipo con acceso
// privilegiado, en un simulador, con un depurador o con ganchos, entre otros, y
// lo manda a la API a través de Detecciones (C23).
//
// Solo reporta: no cierra la app ni bloquea nada (killOnBypass en false). Lo
// fija la sección 8.2 del informe, «Restricciones de diseño». La telemetría
// propia de freeRASP hacia Talsec no se controla desde aquí.

import 'dart:async';

import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb, kReleaseMode;
import 'package:flutter/widgets.dart' show TargetPlatform;
import 'package:freerasp/freerasp.dart';

import 'detecciones_service.dart';

/// SHA-256 del certificado de la clave de publicación del laboratorio
/// (CN=ULima++ Laboratorio, OU=Grupo 4, O=Seguridad de Sistemas, C=PE), en
/// base64. Es público. Una copia firmada con otra clave no coincide.
const String hashCertificadoPublicacion =
    '+xM6ZDV4fGfV3p5twe5LVa1zj0Ow0vhlG/RBnKR8+pA=';

const String _paquete = 'com.example.ulima_plus';

/// Un correo sintético. freeRASP lo exige, y no se pone uno real.
const String _correoSintetico = 'laboratorio@ulima-lab.invalid';

typedef IniciarTalsec =
    Future<void> Function(TalsecConfig config, ThreatCallback callback);

Future<void> _iniciarTalsecReal(
  TalsecConfig config,
  ThreatCallback callback,
) async {
  await Talsec.instance.attachListener(callback);
  await Talsec.instance.start(config);
}

class ProteccionService {
  ProteccionService({
    Future<void> Function(String tipo)? reportar,
    IniciarTalsec? iniciarTalsec,
    bool? esAndroid,
    bool? esRelease,
  }) : _reportar = reportar ?? Detecciones.instancia.reportar,
       _iniciarTalsec = iniciarTalsec ?? _iniciarTalsecReal,
       _esAndroid =
           esAndroid ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android),
       _esRelease = esRelease ?? kReleaseMode;

  final Future<void> Function(String tipo) _reportar;
  final IniciarTalsec _iniciarTalsec;
  final bool _esAndroid;
  final bool _esRelease;

  /// Arranca freeRASP y deja sus callbacks reportando a la API. Solo en
  /// Android. Nunca lanza.
  Future<void> iniciar() async {
    if (!_esAndroid) return;
    try {
      final config = TalsecConfig(
        watcherMail: _correoSintetico,
        isProd: _esRelease,
        killOnBypass: false,
        androidConfig: AndroidConfig(
          packageName: _paquete,
          signingCertHashes: <String>[hashCertificadoPublicacion],
        ),
      );
      final callback = ThreatCallback(
        onAppIntegrity: () => _avisar('appIntegrity'),
        onPrivilegedAccess: () => _avisar('privilegedAccess'),
        onSimulator: () => _avisar('simulator'),
        onDebug: () => _avisar('debug'),
        onHooks: () => _avisar('hooks'),
        onObfuscationIssues: () => _avisar('obfuscationIssues'),
        onUnofficialStore: () => _avisar('unofficialStore'),
      );
      await _iniciarTalsec(config, callback);
    } catch (error) {
      if (kDebugMode) debugPrint('Protección. No arrancó: $error');
    }
  }

  void _avisar(String tipo) => unawaited(_reportar(tipo));
}
