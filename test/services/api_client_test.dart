import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ulima_plus/services/api_client.dart';

void main() {
  test('normaliza API_BASE_URL configurada removiendo slash final', () {
    final client = ApiClient(
      configuredBaseUrl: 'https://u-lima-backend-is-2-one.vercel.app/',
    );

    expect(client.baseUrl, 'https://u-lima-backend-is-2-one.vercel.app');
  });

  // C26 (Cap. VII, R04). En release la URL base debe ser https.
  group('ApiClient.validarBaseUrl (C26)', () {
    test('http con esRelease:true lanza StateError', () {
      expect(
        () => ApiClient.validarBaseUrl(
          'http://10.0.2.2:3000',
          esRelease: true,
        ),
        throwsStateError,
      );
    });

    test('el mensaje del error nombra C26', () {
      expect(
        () => ApiClient.validarBaseUrl('http://x.test', esRelease: true),
        throwsA(
          isA<StateError>().having((e) => e.message, 'message', contains('C26')),
        ),
      );
    });

    test('una URL sin esquema o con otro esquema también lanza en release', () {
      for (final url in ['10.0.2.2:8443', 'ftp://x.test', 'HTTP://x.test']) {
        expect(
          () => ApiClient.validarBaseUrl(url, esRelease: true),
          throwsStateError,
          reason: url,
        );
      }
    });

    test('https devuelve la URL sin la barra final', () {
      expect(
        ApiClient.validarBaseUrl('https://10.0.2.2:8443/', esRelease: true),
        'https://10.0.2.2:8443',
      );
      expect(
        ApiClient.validarBaseUrl('  https://x.test  ', esRelease: true),
        'https://x.test',
      );
    });

    test('http://10.0.2.2:3000 con esRelease:false se acepta', () {
      expect(
        ApiClient.validarBaseUrl('http://10.0.2.2:3000', esRelease: false),
        'http://10.0.2.2:3000',
      );
    });

    test('baseUrl usa la validación (en la prueba no es release)', () {
      expect(
        ApiClient(configuredBaseUrl: 'http://10.0.2.2:3000/').baseUrl,
        'http://10.0.2.2:3000',
      );
    });
  });

  group('build.gradle.kts, la compilación de publicación exige https (C26)', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();

    test('lee dart-defines y detiene preReleaseBuild si la URL no es https', () {
      expect(gradle, contains('dart-defines'));
      expect(gradle, contains('API_BASE_URL='));
      expect(gradle, contains('"preReleaseBuild"'));
      expect(gradle, contains('startsWith("https://")'));
      expect(gradle, contains('C26'));
    });
  });
}
