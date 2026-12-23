import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tema_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../estado/controlador_cabina_conductor.dart';
import '../widgets/aviso_error_cabina.dart';
import '../widgets/aviso_informativo_cabina.dart';
import '../widgets/boton_operacion_cabina.dart';
import '../widgets/hoja_selector_anomalia.dart';
import '../widgets/panel_ruta_activa.dart';
import '../widgets/refresco_periodico.dart';
import '../widgets/selector_ruta_conductor.dart';
import '../widgets/tarjeta_resumen_ruta.dart';

/// Vista operativa de Cabina Oscura para Conductor de Bus (Tarea 4.4).
///
/// Incluye selección de ruta, validación visual estricta de turno (10 min antes
/// y verificación de finalización antes del fin de turno), transmisión GPS
/// continua (GTFS-RT) y cierre de recorrido.
///
/// La lógica vive en [ControladorCabinaConductor]; esta pantalla solo arma la
/// vista y muestra los avisos (SnackBar) de cada acción.
class PantallaConductorBus extends ConsumerWidget {
  const PantallaConductorBus({super.key, this.relojActual});

  /// Reloj inyectable para pruebas deterministas de la regla de turno.
  final DateTime Function()? relojActual;

  DateTime get _ahora => relojActual?.call() ?? DateTime.now();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(proveedorCabinaConductor);
    final controlador = ref.read(proveedorCabinaConductor.notifier);
    final conductor = ref.watch(proveedorSesion)?.conductorBus;

    // Avisa cuando la empresa activa o retira un desvío en la ruta en curso.
    ref.listen<EstadoCabinaConductor>(proveedorCabinaConductor, (
      anterior,
      siguiente,
    ) {
      final mensaje = _mensajeCambioDesvio(anterior, siguiente);
      if (mensaje != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mensaje)));
      }
    });

    return Theme(
      data: TemaBusveeret.cabinaOscura,
      child: Builder(
        builder: (context) {
          final tema = Theme.of(context);

          return Scaffold(
            backgroundColor: tema.scaffoldBackgroundColor,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  // En ruta aprovecha el ancho de una tablet; el resto se lee
                  // mejor en una sola columna.
                  constraints: BoxConstraints(
                    maxWidth:
                        estado.enRuta &&
                            MediaQuery.sizeOf(context).width >=
                                anchoDosColumnas + 48
                        ? 1100
                        : 500,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _EncabezadoCabina(enRuta: estado.enRuta),
                        const SizedBox(height: 24),
                        Text(
                          estado.enRuta ? 'Ruta en curso' : 'Cabina de turno',
                          style: tema.textTheme.displaySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          conductor == null
                              ? 'Conductor de bus'
                              : '${conductor.nombre} · ${conductor.codigoEmpresa}',
                          style: tema.textTheme.bodyLarge?.copyWith(
                            color: tema.textTheme.bodyMedium?.color,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (estado.error != null) ...[
                          AvisoErrorCabina(
                            mensaje: estado.error!,
                            // Si no cargó nada, se ofrece volver a intentarlo.
                            alReintentar: _cargaFallida(estado)
                                ? controlador.cargarCabina
                                : null,
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (estado.errorActualizacion != null) ...[
                          AvisoErrorCabina(
                            mensaje:
                                'No pudimos actualizar tu ruta. ${estado.errorActualizacion!}',
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (estado.aviso != null) ...[
                          AvisoInformativoCabina(mensaje: estado.aviso!),
                          const SizedBox(height: 16),
                        ],
                        if (estado.resumen != null && !estado.enRuta) ...[
                          TarjetaResumenRuta(
                            resumen: estado.resumen!,
                            alCerrar: controlador.cerrarResumen,
                          ),
                          const SizedBox(height: 20),
                        ],
                        if (estado.cargando)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (estado.enRuta)
                          PanelRutaActiva(
                            viaje: estado.viajeActivo!,
                            ruta: estado.rutaSeleccionada,
                            pulsosEnviados: estado.pulsosEnviados,
                            ultimaAnomaliaReportada:
                                estado.ultimaAnomaliaReportada,
                            procesando: estado.procesando,
                            actualizandoRuta: estado.actualizandoRuta,
                            obtenerAhora: () => _ahora,
                            alActualizarRuta: () =>
                                _actualizarRuta(context, controlador),
                            alReportarAnomalia: () =>
                                _reportarAnomalia(context, controlador),
                            alEmitirPulsoGps: controlador.emitirPulsoGps,
                            alFinalizarRuta: () =>
                                _finalizarRuta(context, controlador),
                          )
                        else if (!_cargaFallida(estado))
                          // El permiso de inicio depende de la hora: se revisa solo.
                          RefrescoPeriodico(
                            constructor: (_) =>
                                _construirSelector(estado, controlador),
                          ),
                        const SizedBox(height: 26),
                        BotonOperacionCabina(
                          etiqueta: 'Cerrar sesión',
                          icono: Icons.logout_rounded,
                          alPresionar: () =>
                              _cerrarSesion(context, ref, estado.enRuta),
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

  Widget _construirSelector(
    EstadoCabinaConductor estado,
    ControladorCabinaConductor controlador,
  ) {
    final validacion = estado.validarTurno(_ahora);
    final puedeIniciar =
        estado.rutaSeleccionada != null && (validacion?.permitido ?? false);

    return SelectorRutaConductor(
      rutas: estado.rutasParaElegir,
      sinRutaAsignada: estado.sinRutaAsignada,
      rutaSeleccionadaId: estado.rutaSeleccionadaId,
      validacion: validacion,
      procesando: estado.procesando,
      alSeleccionarRuta: controlador.seleccionarRuta,
      alIniciarRuta: puedeIniciar
          ? () => controlador.iniciarRuta(ahora: _ahora)
          : null,
    );
  }

  /// `true` si la carga inicial falló y no hay nada que mostrar en la cabina.
  static bool _cargaFallida(EstadoCabinaConductor estado) =>
      estado.error != null &&
      !estado.cargando &&
      !estado.enRuta &&
      estado.rutas.isEmpty;

  /// Cierra sesión; si hay una ruta en curso, primero advierte al conductor.
  Future<void> _cerrarSesion(
    BuildContext context,
    WidgetRef ref,
    bool enRuta,
  ) async {
    if (enRuta) {
      final confirmado = await showDialog<bool>(
        context: context,
        // El diálogo se abre fuera del tema de cabina: se le aplica para que
        // el título y el texto se lean sobre el fondo oscuro.
        builder: (contextoDialogo) => Theme(
          data: TemaBusveeret.cabinaOscura,
          child: AlertDialog(
            backgroundColor: ColoresBusveeret.superficieCabina,
            titleTextStyle: TemaBusveeret.cabinaOscura.textTheme.titleLarge
                ?.copyWith(color: ColoresBusveeret.tintaClara),
            contentTextStyle: TemaBusveeret.cabinaOscura.textTheme.bodyMedium
                ?.copyWith(color: ColoresBusveeret.tintaClaraSecundaria),
            title: const Text('Tienes una ruta en curso'),
            content: const Text(
              'Si cierras sesión sin finalizarla, tu bus seguirá apareciendo en ruta '
              'para tu empresa y los pasajeros. Finaliza la ruta antes de salir.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(contextoDialogo).pop(false),
                child: const Text('Seguir en cabina'),
              ),
              TextButton(
                onPressed: () => Navigator.of(contextoDialogo).pop(true),
                child: const Text('Cerrar sesión igual'),
              ),
            ],
          ),
        ),
      );
      if (confirmado != true) return;
    }

    await ref.read(proveedorSesion.notifier).cerrarSesion();
    if (context.mounted) {
      context.go(RutasApp.acceso);
    }
  }

  /// Texto del aviso si cambió el desvío de la misma ruta en curso; `null` si no.
  static String? _mensajeCambioDesvio(
    EstadoCabinaConductor? anterior,
    EstadoCabinaConductor siguiente,
  ) {
    final rutaAntes = anterior?.rutaSeleccionada;
    final rutaAhora = siguiente.rutaSeleccionada;
    if (!siguiente.enRuta ||
        rutaAntes == null ||
        rutaAhora == null ||
        rutaAntes.id != rutaAhora.id) {
      return null;
    }
    final motivoAntes = rutaAntes.tieneDesvioActivo
        ? rutaAntes.desvioActivo!.motivo
        : null;
    final motivoAhora = rutaAhora.tieneDesvioActivo
        ? rutaAhora.desvioActivo!.motivo
        : null;
    if (motivoAntes == motivoAhora) return null;
    if (motivoAhora == null) {
      return 'Tu empresa retiró el desvío. Vuelves al recorrido habitual.';
    }
    return 'Tu empresa activó un desvío: $motivoAhora.';
  }

  Future<void> _actualizarRuta(
    BuildContext context,
    ControladorCabinaConductor controlador,
  ) async {
    final resultado = await controlador.actualizarRuta();
    // Si hubo cambio, el aviso lo muestra el `ref.listen` del desvío; si falló,
    // el recuadro de error de la pantalla.
    if (resultado == ResultadoActualizacionRuta.sinCambios && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tu ruta no tiene cambios.')),
      );
    }
  }

  Future<void> _reportarAnomalia(
    BuildContext context,
    ControladorCabinaConductor controlador,
  ) async {
    final tipo = await mostrarSelectorAnomalia(context);
    if (tipo == null) return;

    final publicada = await controlador.reportarAnomalia(tipo);
    if (publicada && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Anomalía publicada de inmediato: ${tipo.etiqueta}.'),
        ),
      );
    }
  }

  Future<void> _finalizarRuta(
    BuildContext context,
    ControladorCabinaConductor controlador,
  ) async {
    final finalizada = await controlador.finalizarRuta(ahora: _ahora);
    if (finalizada && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ruta finalizada. Difusión GPS detenida.'),
        ),
      );
    }
  }
}

/// Marca y estado de la cabina. Con letra grande el estado baja a otra línea,
/// porque al lado de la marca no cabe.
class _EncabezadoCabina extends StatelessWidget {
  const _EncabezadoCabina({required this.enRuta});

  final bool enRuta;

  @override
  Widget build(BuildContext context) {
    final insignia = InsigniaEstado(
      texto: enRuta ? 'Transmitiendo GPS' : 'En espera',
      tono: enRuta ? TonoInsigniaEstado.activo : TonoInsigniaEstado.pendiente,
    );
    if (MediaQuery.textScalerOf(context).scale(10) <= 13) {
      return EncabezadoMarcaBusveeret(accionDerecha: insignia);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MediaQuery.withNoTextScaling(child: const EncabezadoMarcaBusveeret()),
        const SizedBox(height: 10),
        insignia,
      ],
    );
  }
}
