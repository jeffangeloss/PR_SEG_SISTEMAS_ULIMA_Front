// lib/services/cliente_api_fijado_io.dart
// C27 (Cap. VII, R04). Fijación de la clave pública (SPKI) de la API en Dart.
//
// No se usa <pin-set> de network_security_config, porque dart:io no usa la
// pila de red de Java. El cliente no confía en ninguna CA del sistema
// (withTrustedRoots: false), así que toda conexión TLS pasa por
// badCertificateCallback, que solo la acepta si es el servidor de la API
// (mismo host y puerto) y el SHA-256 de la clave pública de su certificado
// coincide con uno de los pines. Con un proxy de interceptación que presente
// su propio certificado, aunque su CA esté en el sistema, el pin no coincide y
// la conexión no se completa.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// SHA-256 de la clave pública (SPKI) de los certificados de la API, en
/// base64. Son públicos. El primero es el de la clave en uso y el segundo el
/// de la clave de respaldo, que no se despliega y permite rotar sin publicar
/// otra versión de la app (C29).
const Set<String> pinesSpkiApi = <String>{
  'u7AmiVSQ4FKWO0Hx657hdpCcvtKIzCxI/10dFTevB1E=', // A, principal
  'fi7orzWMdyB3MhckLvKZF/N+5+82fZ2E5E/nLWdmOWM=', // B, respaldo
};

/// El cliente con el que la app habla con la API en [base]. Con una [base]
/// https, fija la clave pública del servidor a [pines]. Con otra, desarrollo
/// con http, es el cliente de siempre.
http.Client crearClienteApi(Uri base, {Set<String> pines = pinesSpkiApi}) {
  if (base.scheme != 'https') return http.Client();
  final cliente = HttpClient(context: SecurityContext(withTrustedRoots: false))
    ..badCertificateCallback = (cert, host, port) =>
        host == base.host &&
        port == base.port &&
        pines.contains(pinSpki(cert.der));
  return IOClient(cliente);
}

/// El pin de un certificado: SHA-256 de su SubjectPublicKeyInfo, en base64.
String pinSpki(Uint8List certificadoDer) =>
    base64.encode(sha256.convert(spkiDeDer(certificadoDer)).bytes);

/// Extrae el SubjectPublicKeyInfo (la estructura completa, con su cabecera
/// DER) de un certificado X.509 en DER.
///
/// Certificate ::= SEQUENCE { tbsCertificate, signatureAlgorithm, signature }
/// tbsCertificate ::= SEQUENCE { [0] version OPTIONAL, serialNumber,
///   signature, issuer, validity, subject, subjectPublicKeyInfo, ... }
Uint8List spkiDeDer(Uint8List der) {
  final certificado = _leer(der, 0);
  final tbs = _leer(der, certificado.cuerpo);
  var posicion = tbs.cuerpo;
  final fin = tbs.fin;
  // La versión es opcional y va con la etiqueta [0].
  if (der[posicion] == 0xA0) posicion = _leer(der, posicion).fin;
  // serialNumber, signature, issuer, validity y subject.
  for (var i = 0; i < 5; i++) {
    posicion = _leer(der, posicion).fin;
  }
  if (posicion >= fin) throw const FormatException('Certificado sin SPKI');
  final spki = _leer(der, posicion);
  return Uint8List.sublistView(der, posicion, spki.fin);
}

class _Elemento {
  const _Elemento(this.cuerpo, this.fin);

  /// Dónde empieza el contenido.
  final int cuerpo;

  /// Dónde termina el elemento.
  final int fin;
}

/// Lee la cabecera DER (etiqueta y longitud) que empieza en [inicio].
_Elemento _leer(Uint8List d, int inicio) {
  if (inicio + 2 > d.length) throw const FormatException('DER truncado');
  var i = inicio + 1; // salta la etiqueta
  var largo = d[i++];
  if (largo & 0x80 != 0) {
    final n = largo & 0x7F;
    if (n == 0 || n > 4 || i + n > d.length) {
      throw const FormatException('Longitud DER inválida');
    }
    largo = 0;
    for (var k = 0; k < n; k++) {
      largo = (largo << 8) | d[i++];
    }
  }
  final fin = i + largo;
  if (fin > d.length) throw const FormatException('DER truncado');
  return _Elemento(i, fin);
}
