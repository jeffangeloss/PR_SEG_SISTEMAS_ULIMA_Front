// lib/services/cliente_api_fijado.dart
// C27 (Cap. VII, R04). El cliente HTTP de la API, con la clave pública del
// servidor fijada. Fuera de la web se usa dart:io (cliente_api_fijado_io.dart);
// en la web, donde el navegador valida el certificado, queda el cliente normal
// (cliente_api_fijado_web.dart).

export 'cliente_api_fijado_web.dart'
    if (dart.library.io) 'cliente_api_fijado_io.dart';
