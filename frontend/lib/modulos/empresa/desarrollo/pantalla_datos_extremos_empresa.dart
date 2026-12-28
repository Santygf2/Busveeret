import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../flota_bus/datos/repositorio_flota_bus.dart';
import '../datos/repositorio_conductores_empresa.dart';
import '../datos/repositorio_monitoreo_empresa.dart';
import '../datos/repositorio_rutas_empresa.dart';
import '../presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'datos_extremos_empresa.dart';

/// Ruta solo de desarrollo para ver el panel con datos difíciles.
///
/// Se registra únicamente en modo debug (ver `rutas_empresa.dart`). El
/// escenario vive en la URL (`?datos=peorCaso`) para que recargar lo conserve.
class PantallaDatosExtremosEmpresa extends StatelessWidget {
  const PantallaDatosExtremosEmpresa({super.key, required this.escenario});

  static const String ruta = '/empresa/peor-caso';

  final EscenarioDatosEmpresa escenario;

  static EscenarioDatosEmpresa desdeUrl(String? valor) =>
      EscenarioDatosEmpresa.values.where((e) => e.name == valor).firstOrNull ??
      EscenarioDatosEmpresa.peorCaso;

  @override
  Widget build(BuildContext context) {
    final flota = RepositorioFlotaBusExtremo(escenario);
    return Stack(
      children: [
        ProviderScope(
          key: ValueKey(escenario),
          // En un ProviderScope anidado hay que sobrescribir también los
          // proveedores que dependen de la flota, o seguirían con la demo.
          overrides: [
            proveedorRepositorioFlotaBus.overrideWithValue(flota),
            proveedorRepositorioConductoresEmpresa.overrideWithValue(
              RepositorioConductoresEmpresaSimulado(flota: flota),
            ),
            proveedorRepositorioRutasEmpresa.overrideWithValue(
              RepositorioRutasEmpresaSimulado(flota: flota),
            ),
            // Sin mover los buses: así se ven las horas de señal del escenario.
            proveedorRepositorioMonitoreoEmpresa.overrideWithValue(
              RepositorioMonitoreoEmpresaHttp(flota: flota),
            ),
          ],
          child: const PantallaDashboardEmpresa(),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 12,
          child: SafeArea(
            child: Center(
              child: _SelectorEscenario(
                actual: escenario,
                alElegir: (e) => context.go('$ruta?datos=${e.name}'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Control neutro de desarrollo: no forma parte del diseño que se prueba.
class _SelectorEscenario extends StatelessWidget {
  const _SelectorEscenario({required this.actual, required this.alElegir});

  final EscenarioDatosEmpresa actual;
  final ValueChanged<EscenarioDatosEmpresa> alElegir;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFE5E7EB),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final e in EscenarioDatosEmpresa.values)
              GestureDetector(
                onTap: () => alElegir(e),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: e == actual ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    e.etiqueta,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF111827),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
