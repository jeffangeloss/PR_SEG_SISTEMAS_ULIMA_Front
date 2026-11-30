// lib/services/cliente_api_fijado_web.dart
// C27 en la web. El navegador valida el certificado y no deja a la página
// fijar una clave, así que no hay nada que fijar: queda el cliente normal.

import 'package:http/http.dart' as http;

const Set<String> pinesSpkiApi = <String>{};

http.Client crearClienteApi(Uri base, {Set<String> pines = pinesSpkiApi}) =>
    http.Client();
