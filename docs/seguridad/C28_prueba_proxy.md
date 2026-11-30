# C28. Prueba con proxy de interceptación, en cada versión

Control detectivo del Cap. VII (R04). Antes de entregar una versión se repite la prueba de interceptación de la sección 6.5.4 del informe y se registra el resultado. Con la fijación de la clave pública de la API (C27) la versión de publicación no debe completar la conexión por un proxy que presenta su propio certificado, aunque su CA esté en el sistema del dispositivo.

Este documento es un procedimiento manual. Nada de esto corre en la integración continua, porque necesita un emulador, Burp Suite y la API de laboratorio.

## 1. Qué se automatiza

La parte de código de C27 se prueba con servidores TLS locales y certificados solo de prueba. Corre dentro de `flutter test` y se repite con cada versión, en el Windows con Flutter 3.44.0:

```bash
flutter test test/services/cliente_api_fijado_test.dart
flutter test test/services/api_client_fijado_test.dart
```

`.github/workflows/ci.yml` ejecuta `flutter test` completo en los pull requests hacia `develop` y `main`. En el laboratorio no se sube nada a GitHub, así que se corren a mano.

## 2. Qué se prueba a mano

### Equipos y direcciones

| Qué | Valor |
|---|---|
| API tratada | `https://10.0.2.2:8443` desde el emulador y `https://192.168.56.1:8443` desde la Kali, solo TLS |
| Burp, oyente A | `192.168.56.102:8080`, *invisible proxying*, redirige a `192.168.56.1:3000` por HTTP. Solo para la ejecución E-1 |
| Burp, oyente B | `192.168.56.102:8081`, *invisible proxying*, redirige a `192.168.56.1:8443` con TLS forzado |
| Emulador | `ulimapp_cap7`, arrancado con `-writable-system -no-snapshot -dns-server 127.0.0.1` y con `-http-proxy http://192.168.56.102:8080` o `:8081` según la ejecución |
| CA en el sistema | La de Burp y la de laboratorio en `/system/etc/security/cacerts` |
| Cuenta | La de un alumno de prueba. Cada inicio de sesión revoca el token anterior de esa cuenta |

La CA de Burp se exporta en formato DER antes de activar la redirección, porque con ella activa la dirección `http://burp/cert` llegaría a la API.

### Antes de cada ejecución

1. Anotar la hora de inicio con `T0=$(date -u +%Y-%m-%dT%H:%M:%SZ)`. Todo registro se consulta con `docker logs --since "$T0"` o con `created_at >= '<T0>'`, para que no se mezclen las filas de otras pruebas.
2. Comprobar que las dos CA siguen en `/system/etc/security/cacerts` con `ls -l`.
3. Instalar el APK de la ejecución. Si cambia la firma, `adb uninstall com.example.ulima_plus` antes.
4. Comprobar que el proceso está vivo antes y después con `adb shell pidof com.example.ulima_plus`, y capturar la pantalla. Si la app se cerró, la ejecución no vale para C27.

### Las cuatro ejecuciones

| Ejecución | APK | Proxy | Esperado |
|---|---|---|---|
| E-1. Atribución de capa | APK de control «solo C25», compilado con `API_BASE_URL=http://10.0.2.2:3000` | Oyente A | Ninguna petición en Burp ni en la API de `:3000`. Si llega, C25 no frena a Dart y queda como hallazgo de capa |
| E-2. Control positivo | APK de control «sin C27», con https y el cliente de siempre | Oyente B | Burp muestra `POST /auth/login` y el JWT por HTTPS. Sin este caso la prueba de C27 no vale |
| E-3. Prueba | APK tratado | Oyente B | La app no inicia sesión y sigue abierta. El Event log de Burp muestra el TLS fallido. No hay `Authorization` ni `POST /auth/login` en Burp ni en los registros de la API desde `T0` |
| E-4. Uso legítimo | APK tratado | Ninguno | Inicia sesión. Los registros muestran `POST /auth/login 200` por `https` y la tabla `security_detection` recibe los reportes de C23 desde `T0` |

Orden de arranques del emulador: 1) oyente A con el control «solo C25»; 2) oyente B con «sin C27» y luego el tratado; 3) sin proxy con el tratado. Antes de E-3 se desinstala el APK anterior.

Los APK de control salen de ramas de laboratorio del clon del Windows, compilados con los mismos flags y la misma clave que el tratado. No se integran, no se comparten y se borran al cerrar el capítulo.

### Qué anotar en cada captura

Cada nota de figura dice solo lo que se ve. No se escribe que la fijación rechazó la conexión si eso no aparece en la captura. El historial de Burp del APK tratado puede traer un `GET /lab/version.json` del aviso de versión, que usa su propio cliente y no lleva `Authorization`: no es una petición a la API y se explica en la nota si aparece.

## 3. Registro por versión

Se llena una fila por cada versión que se entrega.

| Versión | SHA-256 del APK | Commit | Flutter | `flutter test` de C27 | E-1 | E-2 | E-3 | E-4 | Fecha |
|---|---|---|---|---|---|---|---|---|---|
| | | | | | | | | | |

Si E-3 muestra una petición `POST /auth/login` con el JWT en Burp, el control no cumple. Se registra como hallazgo y no se maquilla: el criterio de la Tabla 8.1 es que la versión de publicación no complete la conexión ni exponga el JWT.
