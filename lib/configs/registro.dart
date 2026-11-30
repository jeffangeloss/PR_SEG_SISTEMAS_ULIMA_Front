// lib/configs/registro.dart
// C14 (Cap. VII, R02). La app tiene unas 83 llamadas a debugPrint que en una
// versión de publicación escriben en logcat datos de la sesión del usuario. En
// vez de tocar cada llamada, el arranque reemplaza debugPrint por una función
// vacía cuando la compilación no es de depuración.

import 'package:flutter/foundation.dart';

/// Con [depuracion] en false, debugPrint deja de escribir. Con true no cambia
/// nada. `main()` la llama con `kDebugMode`.
void silenciarRegistro({required bool depuracion}) {
  if (depuracion) return;
  debugPrint = (String? message, {int? wrapWidth}) {};
}
