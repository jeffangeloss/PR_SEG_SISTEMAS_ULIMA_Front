// lib/models/version_publicada_model.dart
// Lo que publica version.json en el release latest (RF-AVV-7 de
// specs/features/aviso-version/aviso-version.spec.md), que es la última
// versión del APK, su número de build y la dirección de su descarga.

import '../domain/aviso_version/version_semver.dart';

class VersionPublicada {
  const VersionPublicada({
    required this.version,
    required this.build,
    required this.url,
    this.minima,
  });

  /// X.Y.Z, la versión de la que sale el APK.
  final String version;

  /// El número de ejecución del workflow que compiló el APK.
  final int build;

  /// La dirección de descarga del APK de [version].
  final Uri url;

  /// La versión mínima que puede seguir usándose (C24), o null si no hay. Una
  /// instalación por debajo de esta versión debe actualizarse: el aviso no
  /// deja posponerlo.
  final String? minima;

  /// Si la actualización es obligatoria para quien tiene [instalada].
  bool esObligatoriaPara(String instalada) {
    final m = minima;
    if (m == null) return false;
    final comparacion = compararVersiones(instalada, m);
    return comparacion != null && comparacion < 0;
  }

  /// El dominio y la ruta de los que sale el APK oficial (C22). Sin esto, un
  /// version.json alterado podría mandar a la persona a descargar un APK de
  /// cualquier https.
  static const String _hostOficial = 'github.com';
  static const List<String> _rutaOficial = <String>[
    'meltiruiz',
    'ULima_Frontend_IS2',
    'releases',
    'download',
  ];

  /// Si [u] es un enlace de descarga de la publicación oficial: https, el host
  /// exacto, sin puerto ni usuario, bajo la ruta del release y sin «.» ni «..»
  /// en el camino.
  static bool esEnlaceOficial(Uri u) {
    if (u.scheme != 'https' || u.host != _hostOficial) return false;
    if (u.hasPort || u.userInfo.isNotEmpty) return false;
    final tramos = u.pathSegments;
    if (tramos.length <= _rutaOficial.length) return false;
    if (tramos.any((t) => t == '..' || t == '.')) return false;
    if (tramos.last.isEmpty) return false;
    for (var i = 0; i < _rutaOficial.length; i++) {
      if (tramos[i] != _rutaOficial[i]) return false;
    }
    return true;
  }

  /// Lee el objeto de version.json. Devuelve null si falta un campo o si
  /// alguno es inválido (RF-AVV-6), es decir, si `version` no es una cadena
  /// X.Y.Z, `build` no es un entero que no sea negativo o `url` no es una
  /// dirección https del dominio y la ruta oficiales (C22), porque el botón
  /// «Descargar» la abre fuera de la app.
  static VersionPublicada? desdeJson(Map<String, dynamic> json) {
    final version = json['version'];
    final build = json['build'];
    final url = json['url'];
    if (version is! String || parsearVersion(version) == null) return null;
    if (build is! int || build < 0) return null;
    if (url is! String) return null;
    final direccion = Uri.tryParse(url);
    if (direccion == null || !esEnlaceOficial(direccion)) return null;
    // `minima` es opcional. Si no es una versión X.Y.Z, se ignora.
    final minima = json['minima'];
    return VersionPublicada(
      version: version,
      build: build,
      url: direccion,
      minima: minima is String && parsearVersion(minima) != null ? minima : null,
    );
  }
}
