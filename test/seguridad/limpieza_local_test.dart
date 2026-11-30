// test/seguridad/limpieza_local_test.dart
//
// UNITARIA · C11, borrado de datos locales (Cap. VII, R02). El reporte
// compartido deja una copia en cache/share_plus y la caché temporal guarda
// sílabos y otros archivos del usuario. Las dos limpiezas vacían esos
// directorios, no lanzan nunca y no tocan nada fuera de ellos.
// Archivo probado lib/services/limpieza_local.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ulima_plus/services/limpieza_local.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('limpieza_');
    await Directory('${tmp.path}/share_plus').create();
    await File('${tmp.path}/share_plus/Ausencias_X_S1.csv').writeAsString('a');
    await Directory('${tmp.path}/silabos').create();
    await File('${tmp.path}/silabos/curso.pdf').writeAsString('%PDF');
    await File('${tmp.path}/suelto.csv').writeAsString('b');
  });

  tearDown(() => tmp.delete(recursive: true));

  Future<Directory> proveedor() async => tmp;

  test('vaciarShareExport vacía share_plus y deja lo demás', () async {
    await vaciarShareExport(directorioTemporal: proveedor);

    expect(Directory('${tmp.path}/share_plus').listSync(), isEmpty);
    expect(File('${tmp.path}/silabos/curso.pdf').existsSync(), isTrue);
    expect(File('${tmp.path}/suelto.csv').existsSync(), isTrue);
  });

  test('vaciarShareExport sin la carpeta share_plus no falla', () async {
    await Directory('${tmp.path}/share_plus').delete(recursive: true);

    await vaciarShareExport(directorioTemporal: proveedor);

    expect(File('${tmp.path}/suelto.csv').existsSync(), isTrue);
  });

  test('borrarCacheTemporal vacía todo el directorio temporal', () async {
    await borrarCacheTemporal(directorioTemporal: proveedor);

    expect(tmp.existsSync(), isTrue);
    expect(tmp.listSync(), isEmpty);
  });

  test('si el directorio temporal no se obtiene, no lanza', () async {
    await vaciarShareExport(
      directorioTemporal: () async => throw StateError('sin plugin'),
    );
    await borrarCacheTemporal(
      directorioTemporal: () async => throw StateError('sin plugin'),
    );
  });
}
