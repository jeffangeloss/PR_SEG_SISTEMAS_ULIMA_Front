# Certificados solo de prueba

Estos certificados y claves los usa `test/services/cliente_api_fijado_test.dart`
para levantar un servidor TLS local. No son los de la API de laboratorio (`pki-cap7`) ni de ningun
servicio. Se generaron con `openssl genpkey` y `openssl req -x509`, con vigencia de 100 anios.

- `fijado.*`, EC P-256: el certificado cuya clave publica fija la prueba.
- `otro.*`, EC P-256: otro certificado, que la prueba debe rechazar.
- `rsa.*`, RSA 2048: para comprobar el calculo del SPKI con otra forma de clave.
