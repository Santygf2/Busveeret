import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../nucleo/configuracion/configuracion_entorno.dart';
import '../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../nucleo/widgets/insignia_estado.dart';
import '../tema/tipografia_busveeret.dart';
import 'rutas_app.dart';

/// Enrutador principal de Busveeret. En las tareas 4.2, 4.3 y 4.4 se conectarán
/// aquí las pantallas de autenticación, alternancia de perfil, Wompi y SuperAdmin.
final proveedorEnrutadorApp = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: RutasApp.inicio,
    routes: [
      GoRoute(
        path: RutasApp.inicio,
        builder: (context, state) => const _PantallaBasePreparada(),
      ),
    ],
  );
});

/// Pantalla temporal de verificación de la base Flutter (Paso 0 + Tarea 4.1).
/// Será reemplazada por la pantalla de acceso multi-rol en la tarea 4.2.
class _PantallaBasePreparada extends StatelessWidget {
  const _PantallaBasePreparada();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: 'Base lista',
                      tono: TonoInsigniaEstado.activo,
                    ),
                  ),
                  const SizedBox(height: 36),
                  Text(
                    'Sistema base de interfaz listo',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'La estructura en español, el sistema tipográfico Barlow y los validadores extraídos de las apps de referencia quedaron configurados.',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Divider(),
                  const SizedBox(height: 20),
                  _FilaResumenBase(
                    titulo: 'Entorno activo',
                    detalle: ConfiguracionEntorno.usarModoSimulado
                        ? 'Modo simulado local (listo para integrar con FastAPI)'
                        : ConfiguracionEntorno.urlBaseApi,
                  ),
                  const SizedBox(height: 14),
                  _FilaResumenBase(
                    titulo: 'Siguiente hito',
                    detalle: 'Tarea 4.2: pantallas de acceso multi-rol (Pasajero, Bus y Empresa)',
                  ),
                  const Spacer(),
                  Text(
                    'BVR-01',
                    style: TipografiaBusveeret.credencialTabular(
                      color: tema.colorScheme.primary,
                      tamano: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaResumenBase extends StatelessWidget {
  const _FilaResumenBase({
    required this.titulo,
    required this.detalle,
  });

  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: tema.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(detalle, style: tema.textTheme.bodyMedium),
      ],
    );
  }
}
