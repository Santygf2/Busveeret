import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/tema_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../estado/controlador_sesion.dart';
import '../../modelos/modelos_autenticacion.dart';

/// Vista de aterrizaje autenticado tras el login multi-rol.
///
/// Muestra el contexto real de sesión y sirve como puente limpio mientras se
/// conectan los flujos completos de las tareas 4.3 (alternancia y certificados)
/// y 4.4 (checkout Wompi y SuperAdmin).
class PantallaSesionDestino extends ConsumerWidget {
  const PantallaSesionDestino({
    super.key,
    required this.tituloPanel,
    required this.descripcionPanel,
    this.usarCabinaOscura = false,
  });

  final String tituloPanel;
  final String descripcionPanel;
  final bool usarCabinaOscura;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.watch(proveedorSesion);
    final temaPantalla =
        usarCabinaOscura ? TemaBusveeret.cabinaOscura : TemaBusveeret.claro;

    return Theme(
      data: temaPantalla,
      child: Builder(
        builder: (context) {
          final tema = Theme.of(context);
          final codigoEmpresa =
              sesion?.empresa?.codigoEmpresa ?? sesion?.conductorBus?.codigoEmpresa;

          return Scaffold(
            backgroundColor: tema.scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EncabezadoMarcaBusveeret(
                          accionDerecha: InsigniaEstado(
                            texto: sesion?.rolActivo.etiquetaVisible ?? 'Sesión',
                            tono: TonoInsigniaEstado.activo,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          tituloPanel,
                          style: tema.textTheme.displaySmall,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          descripcionPanel,
                          style: tema.textTheme.bodyLarge?.copyWith(
                            color: tema.textTheme.bodyMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 20),
                        if (sesion != null) ...[
                          _DatoSesion(
                            etiqueta: 'Cuenta activa',
                            valor: sesion.nombreVisible,
                          ),
                          const SizedBox(height: 14),
                          _DatoSesion(
                            etiqueta: 'Identificador',
                            valor: sesion.identificadorPrincipal,
                          ),
                          if (codigoEmpresa != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              'Código único de empresa',
                              style: tema.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              codigoEmpresa,
                              style: TipografiaBusveeret.credencialTabular(
                                color: tema.colorScheme.primary,
                                tamano: 24,
                              ),
                            ),
                          ],
                          if (sesion.empresa != null) ...[
                            const SizedBox(height: 14),
                            InsigniaEstado(
                              texto: sesion.empresa!.estadoSuscripcion.etiquetaVisible,
                              tono: sesion.empresa!.estadoSuscripcion ==
                                      EstadoSuscripcionEmpresa.activa
                                  ? TonoInsigniaEstado.activo
                                  : TonoInsigniaEstado.pendiente,
                            ),
                          ],
                        ],
                        const SizedBox(height: 32),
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
          );
        },
      ),
    );
  }
}

class _DatoSesion extends StatelessWidget {
  const _DatoSesion({
    required this.etiqueta,
    required this.valor,
  });

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: tema.textTheme.bodyMedium),
        const SizedBox(height: 2),
        Text(valor, style: tema.textTheme.titleMedium),
      ],
    );
  }
}
