// test/HU26_sam/export_csv_cajanegra_test.dart
//
// CAJA NEGRA — HU26: exportación de la lista de impedidos a CSV.
// Método: AttendanceRiskService.exportCsv()  — lib/services/attendance_risk_service.dart
//
// Se valida la SALIDA observable por el docente al tocar "Exportar CSV":
//   · nombre del archivo compartido: Ausencias_<Curso>_S<sección>.csv
//   · encabezado de 5 columnas mínimas (C08): Codigo, Apellidos, Nombres,
//     % Ausencia y Estado
//   · una fila por alumno que entrega la API de exportación, con % (1 decimal)
//     y la etiqueta de estado
//   · los campos con coma o comillas se entrecomillan (RFC 4180)
//   · el diálogo de compartir recibe ese mismo archivo y el texto del reporte
//
// El espía de compartir lee el contenido del archivo dentro de share(), porque
// después de compartir el archivo se puede borrar (C11).
//
// DOBLES DE PRUEBA (plataformas nativas, no lógica):
//   · PathProviderPlatform -> carpeta temporal del test (sin canal nativo)
//   · SharePlatform        -> espía que captura qué se compartió
// La generación del CSV (StringBuffer + formato) es 100% real.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:ulima_plus/models/at_risk_student_model.dart';
import 'package:ulima_plus/services/api_client.dart';
import 'package:ulima_plus/services/attendance_risk_service.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.tempPath);

  final String tempPath;

  @override
  Future<String?> getTemporaryPath() async => tempPath;
}

class _SpyShare extends SharePlatform {
  ShareParams? ultimo;

  /// Lo que decía el archivo en el momento de compartir.
  String? contenido;

  /// Si el archivo existía en el momento de compartir.
  bool? existia;

  @override
  Future<ShareResult> share(ShareParams params) async {
    ultimo = params;
    final f = File(params.files!.single.path);
    existia = f.existsSync();
    contenido = existia! ? f.readAsStringSync() : null;
    return ShareResult('ok', ShareResultStatus.success);
  }
}

const String _encabezado = 'Codigo,Apellidos,Nombres,% Ausencia,Estado';

/// Las líneas del CSV que recibió el espía.
List<String> _lineas(_SpyShare share) =>
    share.contenido!.trim().split(RegExp(r'\r?\n'));

AtRiskStudent alumno({
  required String code,
  required String firstName,
  required String lastName,
  required double pct,
  required String status,
  int? faltas,
}) =>
    AtRiskStudent(
      code: code,
      firstName: firstName,
      lastName: lastName,
      absentHours: 0,
      totalHours: 0,
      absencePercentage: pct,
      status: status,
      missingFaltas: faltas,
    );

/// Un ApiClient que responde la exportación sin red ni sesión.
class _ApiFalso extends ApiClient {
  _ApiFalso(this.respuesta);

  final Map<String, dynamic> respuesta;
  String? ultimaRuta;
  String? ultimoMetodo;

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
    String? token,
  }) async {
    ultimoMetodo = 'POST';
    ultimaRuta = path;
    return respuesta;
  }
}

void main() {
  // Un ÚNICO spy compartido: share_plus cachea la plataforma en el primer uso,
  // por lo que instalar un spy nuevo por test dejaría ciegos a los siguientes.
  final share = _SpyShare();
  setUpAll(() {
    SharePlatform.instance = share;
  });
  setUp(() {
    share.ultimo = null;
    share.contenido = null;
    share.existia = null;
  });

  Future<void> exportar(
    List<AtRiskStudent> estudiantes,
    String curso,
    String seccion,
  ) async {
    final tmp = await Directory.systemTemp.createTemp('hu26_csv_');
    addTearDown(() => tmp.delete(recursive: true));
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    await AttendanceRiskService().exportCsv(estudiantes, curso, seccion);
  }

  test('CN1: genera Ausencias_<Curso>_S<sección>.csv con encabezado de 5 columnas y una fila por alumno', () async {
    await exportar([
      alumno(
        code: '20230001',
        firstName: 'Maria',
        lastName: 'Garcia Lopez',
        pct: 40.0,
        status: 'impedido',
      ),
      alumno(
        code: '20230002',
        firstName: 'Luis',
        lastName: 'Torres Vega',
        pct: 21.5,
        status: 'en_riesgo',
        faltas: 2,
      ),
    ], 'Ingenieria de Software', '801');

    // El archivo se crea con el curso saneado (espacios -> _) y la sección.
    expect(share.existia, isTrue);
    expect(
      share.ultimo!.files!.single.path,
      endsWith('Ausencias_Ingenieria_de_Software_S801.csv'),
    );

    final lineas = _lineas(share);
    expect(lineas, hasLength(3));
    expect(lineas[0], _encabezado);
    expect(lineas[1], '20230001,Garcia Lopez,Maria,40.0,Impedido');
    expect(lineas[2], '20230002,Torres Vega,Luis,21.5,En Riesgo: a 2 faltas');

    // El diálogo de compartir recibió el texto del reporte.
    expect(
      share.ultimo!.text,
      'Reporte de ausencias - Ingenieria de Software (Seccion 801)',
    );
  });

  test('CN2: lista vacía -> CSV solo con el encabezado (sin filas fantasma)', () async {
    await exportar(const [], 'Calculo 1', '305');

    expect(share.existia, isTrue);
    expect(
      share.ultimo!.files!.single.path,
      endsWith('Ausencias_Calculo_1_S305.csv'),
    );
    final lineas = _lineas(share);
    expect(lineas, hasLength(1));
    expect(lineas[0], _encabezado);
  });

  test('CN3: el CSV no lleva la columna Ciclo ni las horas (minimización, C08)', () async {
    await exportar([
      alumno(
        code: '20230003',
        firstName: 'Rosa',
        lastName: 'Nunez Prado',
        pct: 30.0,
        status: 'impedido',
      ),
    ], 'Fisica 1', '402');

    final lineas = _lineas(share);
    expect(lineas[0], isNot(contains('Ciclo')));
    expect(lineas[0], isNot(contains('Horas')));
    expect(lineas[1].split(','), hasLength(5));
    expect(lineas[1], '20230003,Nunez Prado,Rosa,30.0,Impedido');
    expect(lineas[1].contains('null'), isFalse);
  });

  test('CN4: el porcentaje se redondea SIEMPRE a 1 decimal (33.333 -> 33.3, 25 -> 25.0)', () async {
    await exportar([
      alumno(
        code: '20230004',
        firstName: 'Ana',
        lastName: 'Rios Vela',
        pct: 33.333,
        status: 'impedido',
      ),
      alumno(
        code: '20230005',
        firstName: 'Jose',
        lastName: 'Diaz Melo',
        pct: 25.0,
        status: 'impedido',
      ),
    ], 'Quimica', '110');

    final lineas = _lineas(share);
    expect(lineas[1].split(',')[3], '33.3');
    expect(lineas[2].split(',')[3], '25.0');
  });

  test('CN5: etiqueta de Estado por clase de equivalencia (normal / en_riesgo sin faltas / desconocido)', () async {
    await exportar([
      alumno(
        code: '20230006',
        firstName: 'Ivan',
        lastName: 'Soto Paz',
        pct: 2.0,
        status: 'normal',
      ),
      // en_riesgo SIN missingFaltas: statusLabel pasa el status crudo.
      alumno(
        code: '20230007',
        firstName: 'Lia',
        lastName: 'Vega Ruiz',
        pct: 20.0,
        status: 'en_riesgo',
      ),
      // status fuera del dominio conocido: passthrough (clase inválida documentada).
      alumno(
        code: '20230008',
        firstName: 'Teo',
        lastName: 'Mora Solis',
        pct: 10.0,
        status: 'suspendido',
      ),
    ], 'Redes', '220');

    final lineas = _lineas(share);
    expect(lineas[1].split(',').last, 'Normal');
    expect(lineas[2].split(',').last, 'en_riesgo');
    expect(lineas[3].split(',').last, 'suspendido');
  });

  test('CN6: el nombre del curso se sanea para el archivo (símbolos fuera, espacios -> _)', () async {
    await exportar(const [], 'Prog. Web 2', '901');

    // El punto se elimina y los espacios pasan a guion bajo.
    expect(
      share.ultimo!.files!.single.path,
      endsWith('Ausencias_Prog_Web_2_S901.csv'),
    );
    // El texto de compartir conserva el nombre ORIGINAL del curso.
    expect(share.ultimo!.text, 'Reporte de ausencias - Prog. Web 2 (Seccion 901)');
  });

  test('CN7: un apellido con coma se entrecomilla y no desplaza las columnas (RFC 4180)', () async {
    await exportar([
      alumno(
        code: '20230009',
        firstName: 'Juan',
        lastName: 'Salas, De la Cruz',
        pct: 40.0,
        status: 'impedido',
      ),
    ], 'Base de Datos', '512');

    final lineas = _lineas(share);
    expect(lineas[1], '20230009,"Salas, De la Cruz",Juan,40.0,Impedido');
  });

  test('CN8: una comilla dentro del campo se duplica', () async {
    await exportar([
      alumno(
        code: '20230010',
        firstName: 'Ana "Anita"',
        lastName: 'Paz',
        pct: 50.0,
        status: 'impedido',
      ),
    ], 'Etica', '601');

    expect(_lineas(share)[1], '20230010,Paz,"Ana ""Anita""",50.0,Impedido');
  });

  test('CN9 (C11): tras compartir se borran el CSV y la copia de share_plus', () async {
    final tmp = await Directory.systemTemp.createTemp('hu26_csv_borrado_');
    addTearDown(() => tmp.delete(recursive: true));
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    // La copia que share_plus deja en cache/share_plus al compartir.
    await Directory('${tmp.path}/share_plus').create();
    await File('${tmp.path}/share_plus/Ausencias_Redes_S220.csv')
        .writeAsString('copia');

    await AttendanceRiskService().exportCsv([
      alumno(
        code: '20230001',
        firstName: 'Ana',
        lastName: 'Paz',
        pct: 40.0,
        status: 'impedido',
      ),
    ], 'Redes', '220');

    // En el momento de compartir el archivo existía y traía los datos.
    expect(share.existia, isTrue);
    expect(_lineas(share), hasLength(2));
    // Después ya no queda ni el original ni la copia.
    expect(File('${tmp.path}/Ausencias_Redes_S220.csv').existsSync(), isFalse);
    expect(Directory('${tmp.path}/share_plus').listSync(), isEmpty);
  });

  group('fetchExport (C08, la API entrega solo impedidos y en riesgo)', () {
    test('pide POST .../export y lee los alumnos de la respuesta', () async {
      final api = _ApiFalso({
        'students': [
          {
            'code': '20230001',
            'lastName': 'Garcia',
            'firstName': 'Maria',
            'absencePercentage': 40.0,
            'status': 'impedido',
            'missingFaltas': null,
          },
          {
            'code': '20230002',
            'lastName': 'Torres',
            'firstName': 'Luis',
            'absencePercentage': 21.5,
            'status': 'en_riesgo',
            'missingFaltas': 2,
          },
        ],
      });

      final filas = await AttendanceRiskService(api: api).fetchExport('42');

      expect(api.ultimoMetodo, 'POST');
      expect(
        api.ultimaRuta,
        '/attendance-risk/sections/42/attendance-risk/export',
      );
      expect(filas.map((f) => f.code), ['20230001', '20230002']);
      expect(filas[1].statusLabel, 'En Riesgo: a 2 faltas');
    });

    test('sin students en la respuesta devuelve una lista vacía', () async {
      final filas = await AttendanceRiskService(
        api: _ApiFalso(<String, dynamic>{}),
      ).fetchExport('42');
      expect(filas, isEmpty);
    });
  });
}
