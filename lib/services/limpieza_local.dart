// lib/services/limpieza_local.dart
// C11 (Cap. VII, R02). Borra del teléfono lo que el usuario deja en la caché
// temporal. El reporte de ausencias se copia a cache/share_plus al compartirlo
// y el menú de compartir solo la vacía al comenzar otro compartir, así que la
// app la vacía al terminar de compartir y al cerrar sesión. Nunca lanza: si el
// plugin o el directorio no están, no hay nada que borrar.

import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

/// Quién entrega la caché temporal. Las pruebas inyectan una carpeta propia.
typedef ProveedorDeDirectorio = Future<Directory> Function();

/// Borra todo lo que hay dentro de [directorio], sin borrar el directorio.
Future<void> _vaciar(Directory directorio) async {
  if (!await directorio.exists()) return;
  await for (final entrada in directorio.list(followLinks: false)) {
    try {
      await entrada.delete(recursive: true);
    } catch (error) {
      debugPrint('Limpieza local. No se borró ${entrada.path}: $error');
    }
  }
}

/// Vacía cache/share_plus, donde share_plus deja la copia del archivo
/// compartido.
Future<void> vaciarShareExport({
  ProveedorDeDirectorio directorioTemporal = getTemporaryDirectory,
}) async {
  try {
    final tmp = await directorioTemporal();
    await _vaciar(Directory('${tmp.path}/share_plus'));
  } catch (error) {
    debugPrint('Limpieza local. No se vació share_plus: $error');
  }
}

/// Vacía toda la caché temporal, incluida share_plus y los sílabos
/// descargados. Se llama al cerrar sesión.
Future<void> borrarCacheTemporal({
  ProveedorDeDirectorio directorioTemporal = getTemporaryDirectory,
}) async {
  try {
    await _vaciar(await directorioTemporal());
  } catch (error) {
    debugPrint('Limpieza local. No se vació la caché: $error');
  }
}
