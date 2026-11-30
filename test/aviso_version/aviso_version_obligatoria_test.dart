// test/aviso_version/aviso_version_obligatoria_test.dart
//
// UNITARIA y WIDGET · C24, actualización obligatoria (Cap. VII, R03). Un
// version.json con `minima` marca como obligatoria la actualización de toda
// instalación por debajo de esa versión: el aviso ignora la versión pospuesta
// y el diálogo no tiene «Más tarde», no se cierra al tocar fuera ni con atrás
// y «Descargar» abre el APK sin cerrarlo. Sin `minima`, o con la instalada en
// la mínima o por encima, el aviso se comporta como siempre (RF-AVV-3 y 4).
// Archivos probados lib/models/version_publicada_model.dart,
// lib/services/aviso_version_service.dart y
// lib/components/aviso_version/aviso_version_dialog.dart.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulima_plus/components/aviso_version/aviso_version_dialog.dart';
import 'package:ulima_plus/models/version_publicada_model.dart';
import 'package:ulima_plus/services/aviso_version_service.dart';

String _apk(String v) =>
    'https://github.com/meltiruiz/ULima_Frontend_IS2/releases/download/'
    'v$v/ulima.apk';

Map<String, dynamic> _json(String version, {Object? minima}) => {
  'version': version,
  'build': 3,
  'url': _apk(version),
  'minima': ?minima,
};

AvisoVersionService _servicio(
  Map<String, dynamic> json, {
  required String instalada,
}) => AvisoVersionService(
  cliente: MockClient((_) async => http.Response(jsonEncode(json), 200)),
  versionInstalada: instalada,
);

void main() {
  group('VersionPublicada.minima', () {
    test('lee una mínima válida', () {
      final v = VersionPublicada.desdeJson(_json('2.3.0', minima: '2.3.0'));
      expect(v?.minima, '2.3.0');
    });

    test('sin mínima, no es obligatoria para nadie', () {
      final v = VersionPublicada.desdeJson(_json('2.3.0'))!;
      expect(v.minima, isNull);
      expect(v.esObligatoriaPara('1.0.0'), isFalse);
    });

    test('una mínima que no es X.Y.Z se ignora', () {
      for (final minima in <Object>['dos', '2.3', '', 3, true]) {
        final v = VersionPublicada.desdeJson(_json('2.3.0', minima: minima));
        expect(v, isNotNull, reason: '$minima');
        expect(v!.minima, isNull, reason: '$minima');
      }
    });

    test('es obligatoria solo para una instalada por debajo de la mínima', () {
      final v = VersionPublicada.desdeJson(_json('2.3.0', minima: '2.3.0'))!;
      expect(v.esObligatoriaPara('2.2.0'), isTrue);
      expect(v.esObligatoriaPara('2.2.9'), isTrue);
      expect(v.esObligatoriaPara('2.3.0'), isFalse);
      expect(v.esObligatoriaPara('2.4.0'), isFalse);
      expect(v.esObligatoriaPara('sin versión'), isFalse);
    });
  });

  group('el servicio y la pospuesta', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{
        AvisoVersionService.clavePospuesta: '2.3.0',
      });
    });

    test('una actualización normal pospuesta no vuelve a avisar', () async {
      final v = await _servicio(
        _json('2.3.0'),
        instalada: '2.2.0',
      ).versionParaAvisar();
      expect(v, isNull);
    });

    test('una obligatoria ignora la pospuesta y avisa', () async {
      final v = await _servicio(
        _json('2.3.0', minima: '2.3.0'),
        instalada: '2.2.0',
      ).versionParaAvisar();
      expect(v?.version, '2.3.0');
      expect(v!.esObligatoriaPara('2.2.0'), isTrue);
    });

    test('con la instalada en la mínima, la pospuesta sigue valiendo', () async {
      // La publicada es 2.4.0, la mínima 2.2.0 y la instalada ya la cumple.
      SharedPreferences.setMockInitialValues(<String, Object>{
        AvisoVersionService.clavePospuesta: '2.4.0',
      });
      final v = await _servicio(
        _json('2.4.0', minima: '2.2.0'),
        instalada: '2.2.0',
      ).versionParaAvisar();
      expect(v, isNull);
    });
  });

  group('el diálogo obligatorio', () {
    final obligatoria = VersionPublicada(
      version: '2.3.0',
      build: 3,
      url: Uri.parse(_apk('2.3.0')),
      minima: '2.3.0',
    );
    late List<Uri> abiertas;
    late List<String> pospuestas;
    late Future<void> cierre;

    Future<void> mostrar(WidgetTester tester) async {
      abiertas = <Uri>[];
      pospuestas = <String>[];
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SizedBox.expand())),
      );
      cierre = mostrarAvisoVersion(
        tester.element(find.byType(Scaffold)),
        publicada: obligatoria,
        instalada: '2.2.0',
        alPosponer: (v) async => pospuestas.add(v),
        abrir: (u) async {
          abiertas.add(u);
          return true;
        },
      );
      await tester.pumpAndSettle();
    }

    testWidgets('no tiene «Más tarde» y sí «Descargar»', (tester) async {
      await mostrar(tester);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Más tarde'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Descargar'), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
      expect(find.textContaining('2.3.0'), findsWidgets);
      expect(find.textContaining('2.2.0'), findsWidgets);
    });

    testWidgets('no se cierra al tocar fuera', (tester) async {
      await mostrar(tester);

      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(pospuestas, isEmpty);
    });

    testWidgets('no se cierra con el botón atrás', (tester) async {
      await mostrar(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(pospuestas, isEmpty);
    });

    testWidgets('«Descargar» abre el APK y el diálogo sigue ahí', (tester) async {
      await mostrar(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Descargar'));
      await tester.pumpAndSettle();

      expect(abiertas, [Uri.parse(_apk('2.3.0'))]);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(pospuestas, isEmpty);
    });

    testWidgets('si abrir falla, el diálogo sigue ahí y el error no sale', (
      tester,
    ) async {
      abiertas = <Uri>[];
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SizedBox.expand())),
      );
      cierre = mostrarAvisoVersion(
        tester.element(find.byType(Scaffold)),
        publicada: obligatoria,
        instalada: '2.2.0',
        alPosponer: (_) async {},
        abrir: (_) async => throw StateError('sin navegador'),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Descargar'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con la instalada en la mínima el diálogo es el de siempre', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: SizedBox.expand())),
      );
      final normal = VersionPublicada(
        version: '2.4.0',
        build: 4,
        url: Uri.parse(_apk('2.4.0')),
        minima: '2.2.0',
      );
      cierre = mostrarAvisoVersion(
        tester.element(find.byType(Scaffold)),
        publicada: normal,
        instalada: '2.2.0',
        alPosponer: (_) async {},
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextButton, 'Más tarde'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Descargar'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Más tarde'));
      await tester.pumpAndSettle();
      await cierre;
    });
  });
}
