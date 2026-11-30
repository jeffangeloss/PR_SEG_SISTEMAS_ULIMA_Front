// lib/services/detecciones_service.dart
// C23 (Cap. VII, R03). Reporta a la API lo que detecta la protección en
// tiempo de ejecución (C19): POST /security/detections con el tipo de amenaza y
// la versión de la app.
//
// - Sale por el cliente de la API con la clave pública fijada (C27) y no por
//   ApiClient, así un 401 nunca llama a clearSession ni lleva al login y el
//   reporte no sale sin fijar.
// - Un envío por tipo y por sesión. Lo detectado sin sesión se reenvía con el
//   token al iniciar sesión, para que la API lo asocie al usuario (C24).
// - StorageService se registra después de runApp (carga_del_arranque.dart), así
//   que lo que se detecta antes queda en cola hasta que la carga termine.
// - Nunca lanza: un fallo de red, un 401 o un 500 no cambian nada en la app.
// El nombre «detecciones» y los tipos son los de la API.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../domain/aviso_version/version_semver.dart';
import 'api_client.dart';
import 'cliente_api_fijado.dart';
import 'storage_service.dart';

/// Crea el cliente con el que se habla con la API en [base].
typedef CrearClienteApi =
    http.Client Function(Uri base, {Set<String> pines});

class Detecciones {
  Detecciones({
    String? baseUrl,
    String? version,
    CrearClienteApi? crearCliente,
    Set<String>? pines,
    bool Function()? almacenListo,
    Future<String?> Function()? obtenerToken,
    this.tope = const Duration(seconds: 10),
  }) : _baseUrl = baseUrl,
       _version = version ?? const String.fromEnvironment('APP_VERSION'),
       _crearCliente = crearCliente ?? crearClienteApi,
       _pines = pines,
       _almacenListo = almacenListo ?? Get.isRegistered<StorageService>,
       _obtenerToken = obtenerToken ?? (() => StorageService.to.savedToken);

  /// La instancia que usa la app.
  static final Detecciones instancia = Detecciones();

  /// Los tipos que acepta la API (zod estricto del lado del servidor).
  static const Set<String> tiposValidos = <String>{
    'appIntegrity',
    'privilegedAccess',
    'simulator',
    'debug',
    'hooks',
    'obfuscationIssues',
    'unofficialStore',
  };

  final String? _baseUrl;
  final String _version;
  final CrearClienteApi _crearCliente;
  final Set<String>? _pines;
  final bool Function() _almacenListo;
  final Future<String?> Function() _obtenerToken;
  final Duration tope;

  http.Client? _cliente;

  /// Los tipos detectados en este proceso.
  final Set<String> _detectados = <String>{};

  /// Los que ya salieron con la sesión de este usuario.
  final Set<String> _conSesion = <String>{};

  /// Los que ya salieron sin sesión.
  final Set<String> _sinSesion = <String>{};

  /// Avisa que la protección detectó [tipo]. Si el almacenamiento todavía no
  /// existe, queda en cola hasta [alCargarAlmacen].
  Future<void> reportar(String tipo) async {
    try {
      if (!tiposValidos.contains(tipo)) return;
      _detectados.add(tipo);
      if (!_almacenListo()) return;
      if (_conSesion.contains(tipo) || _sinSesion.contains(tipo)) return;
      await _enviar(tipo);
    } catch (error) {
      _anotar('No se reportó $tipo. Falló con $error');
    }
  }

  /// La carga del arranque terminó y StorageService existe: sale la cola.
  Future<void> alCargarAlmacen() async {
    for (final tipo in _detectados.toList()) {
      if (_conSesion.contains(tipo) || _sinSesion.contains(tipo)) continue;
      await _enviar(tipo);
    }
  }

  /// Hay una sesión nueva: lo detectado que no salió con ella se reenvía con
  /// su token.
  Future<void> alIniciarSesion() async {
    if (!_almacenListo()) return;
    for (final tipo in _detectados.toList()) {
      if (_conSesion.contains(tipo)) continue;
      await _enviar(tipo);
    }
  }

  /// Se cerró la sesión: la siguiente recibirá otra vez los reportes.
  void alCerrarSesion() => _conSesion.clear();

  Future<void> _enviar(String tipo) async {
    Set<String>? marcado;
    try {
      String? token;
      try {
        token = await _obtenerToken();
      } catch (_) {
        token = null;
      }
      final conSesion = token != null && token.isNotEmpty;
      // Se marca antes de enviar para que dos avisos seguidos no manden dos.
      marcado = conSesion ? _conSesion : _sinSesion;
      marcado.add(tipo);

      final base = Uri.parse(_baseUrl ?? ApiClient().baseUrl);
      final cliente = _cliente ??= _pines == null
          ? _crearCliente(base)
          : _crearCliente(base, pines: _pines);
      final respuesta = await cliente
          .post(
            base.resolve('/security/detections'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (conSesion) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(<String, String>{
              'tipo': tipo,
              'version': parsearVersion(_version) == null ? '0.0.0' : _version,
            }),
          )
          .timeout(tope);
      if (respuesta.statusCode != 204) {
        _anotar('La API respondió ${respuesta.statusCode} a $tipo');
      }
    } catch (error) {
      // Si no hubo respuesta, el reporte no salió: queda para el próximo
      // inicio de sesión.
      marcado?.remove(tipo);
      _anotar('No se reportó $tipo. Falló con $error');
    }
  }

  void _anotar(String mensaje) {
    if (kDebugMode) debugPrint('Detecciones. $mensaje');
  }
}
