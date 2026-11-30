// lib/services/pantalla_segura.dart
// C12 (Cap. VII, R02). Bloquea las capturas de pantalla, la grabación y la
// vista previa de Recientes mientras haya una pantalla con datos de terceros
// abierta (alumnos en riesgo, asistencia y notas). El lado nativo es
// MainActivity.kt, que pone o quita FLAG_SECURE en la ventana. El contador
// permite que dos pantallas protegidas convivan (una entra antes de que la
// otra salga) sin quitar la protección a la que sigue abierta.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const MethodChannel _canal = MethodChannel('ulima/pantalla_segura');

class PantallaSeguraContador {
  PantallaSeguraContador._();

  static int _activas = 0;

  /// Cuántas pantallas protegidas hay abiertas.
  static int get activas => _activas;

  @visibleForTesting
  static void reiniciar() => _activas = 0;

  static Future<void> activar() async {
    _activas++;
    if (_activas == 1) await _llamar('activar');
  }

  static Future<void> desactivar() async {
    if (_activas == 0) return;
    _activas--;
    if (_activas == 0) await _llamar('desactivar');
  }

  /// Si no hay lado nativo (iOS, web, pruebas) no pasa nada.
  static Future<void> _llamar(String metodo) async {
    try {
      await _canal.invokeMethod<void>(metodo);
    } on MissingPluginException {
      // Sin implementación nativa en esta plataforma.
    } catch (error) {
      debugPrint('Pantalla segura. $metodo falló con $error');
    }
  }
}

/// Envuelve una pantalla para que no se pueda capturar mientras esté abierta.
class PantallaSegura extends StatefulWidget {
  const PantallaSegura({super.key, required this.child});

  final Widget child;

  @override
  State<PantallaSegura> createState() => _PantallaSeguraState();
}

class _PantallaSeguraState extends State<PantallaSegura> {
  @override
  void initState() {
    super.initState();
    PantallaSeguraContador.activar();
  }

  @override
  void dispose() {
    PantallaSeguraContador.desactivar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
