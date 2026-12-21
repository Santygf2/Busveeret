import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../estado/controlador_sesion.dart';
import '../../modelos/modelos_autenticacion.dart';
import '../widgets/selector_perfil_particular.dart';

/// Espacio autenticado compartido para Pasajero y Conductor Particular.
///
/// Permite alternar entre ambos dashboards sin cerrar sesión y acceder al
/// flujo de carga de certificados cuando el usuario aún no está aprobado.
class PantallaPanelUsuario extends ConsumerWidget {
  const PantallaPanelUsuario({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    final sesion = ref.watch(proveedorSesion);
    final esConductorParticular =
        sesion?.rolActivo == RolUsuario.conductorParticular;

    return Scaffold(
      backgroundColor: tema.brightness == Brightness.dark
          ? const Color(0xFF040B16)
          : tema.scaffoldBackgroundColor,
      body: Container(
        decoration: tema.brightness == Brightness.dark
            ? const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF071428),
                    Color(0xFF040B16),
                  ],
                ),
              )
            : null,
        child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: sesion?.rolActivo.etiquetaVisible ?? 'Pasajero',
                      tono: TonoInsigniaEstado.activo,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    esConductorParticular
                        ? 'Panel de conductor particular'
                        : 'Panel de pasajero',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    esConductorParticular
                        ? 'Tu perfil está aprobado para publicar rutas particulares y recibir solicitudes de cupo.'
                        : 'Consulta buses en tiempo real, viajes particulares o cambia a tu vista de conductor.',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SelectorPerfilParticular(),
                  const SizedBox(height: 22),
                  const Divider(),
                  const SizedBox(height: 20),
                  if (sesion != null) ...[
                    Text('Cuenta activa', style: tema.textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    Text(sesion.nombreVisible, style: tema.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      sesion.identificadorPrincipal,
                      style: tema.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 20),
                  _ResumenCapacidadPanel(
                    titulo: esConductorParticular
                        ? 'Rutas particulares'
                        : 'Buses y rutas cercanas',
                    descripcion: esConductorParticular
                        ? 'En el Módulo 03 podrás publicar viajes en curso o programados con política de mascotas.'
                        : 'Consulta el mapa OpenStreetMap en vivo, precios, paradas oficiales y alertas de voz a 5, 3 y 1 minuto.',
                  ),
                  if (!esConductorParticular) ...[
                    const SizedBox(height: 16),
                    BotonAccionBusveeret(
                      etiqueta: 'Ver buses en tiempo real',
                      icono: Icons.directions_bus_rounded,
                      alPresionar: () => context.go(RutasApp.pasajeroBuses),
                    ),
                    const SizedBox(height: 10),
                    BotonAccionBusveeret(
                      etiqueta: 'Buscar viaje particular',
                      variante: VarianteBotonBusveeret.secundario,
                      icono: Icons.directions_car_outlined,
                      alPresionar: () =>
                          context.go(RutasApp.pasajeroParticular),
                    ),
                    const SizedBox(height: 10),
                    BotonAccionBusveeret(
                      etiqueta: 'Registrar mascota',
                      variante: VarianteBotonBusveeret.secundario,
                      icono: Icons.pets_rounded,
                      alPresionar: () => context.push(RutasApp.registroMascota),
                    ),
                    const SizedBox(height: 10),
                    BotonAccionBusveeret(
                      etiqueta: 'Asistente IA de rutas',
                      variante: VarianteBotonBusveeret.secundario,
                      icono: Icons.chat_bubble_outline_rounded,
                      alPresionar: () =>
                          context.go(RutasApp.chatIaTransporte),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    BotonAccionBusveeret(
                      etiqueta: 'Gestionar rutas particulares',
                      icono: Icons.directions_car_outlined,
                      alPresionar: () =>
                          context.push(RutasApp.gestionConductorParticular),
                    ),
                  ],
                  const SizedBox(height: 28),
                  BotonAccionBusveeret(
                    etiqueta: 'Cerrar sesión',
                    variante: VarianteBotonBusveeret.secundario,
                    icono: Icons.logout_rounded,
                    alPresionar: () async {
                      await ref.read(proveedorSesion.notifier).cerrarSesion();
                      if (context.mounted) {
                        context.go(RutasApp.acceso);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _ResumenCapacidadPanel extends StatelessWidget {
  const _ResumenCapacidadPanel({
    required this.titulo,
    required this.descripcion,
  });

  final String titulo;
  final String descripcion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: tema.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(descripcion, style: tema.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
