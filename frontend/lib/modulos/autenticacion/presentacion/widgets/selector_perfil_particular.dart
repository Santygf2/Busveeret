import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/widgets/barra_segmentada_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../estado/controlador_sesion.dart';
import '../../modelos/modelos_autenticacion.dart';

/// Selector de cambio de perfil sin cerrar sesión (Pasajero <-> Conductor Particular).
///
/// Si el usuario aún no está aprobado por SuperAdmin, bloquea la operación de
/// conductor y guía directamente hacia la carga de certificados o estado de revisión.
class SelectorPerfilParticular extends ConsumerStatefulWidget {
  const SelectorPerfilParticular({super.key});

  @override
  ConsumerState<SelectorPerfilParticular> createState() =>
      _SelectorPerfilParticularState();
}

class _SelectorPerfilParticularState
    extends ConsumerState<SelectorPerfilParticular> {
  bool _cambiando = false;
  bool _mostrarBloqueoConductor = false;
  String? _mensajeError;

  Future<void> _seleccionarRol(RolUsuario rolDestino) async {
    final sesion = ref.read(proveedorSesion);
    final usuario = sesion?.usuario;
    if (sesion == null || usuario == null || _cambiando) return;
    if (rolDestino == sesion.rolActivo) {
      setState(() {
        _mostrarBloqueoConductor = false;
        _mensajeError = null;
      });
      return;
    }

    if (rolDestino == RolUsuario.conductorParticular &&
        usuario.estadoConductorParticular != EstadoConductorParticular.aprobado) {
      setState(() {
        _mostrarBloqueoConductor = true;
        _mensajeError = null;
      });
      return;
    }

    setState(() {
      _cambiando = true;
      _mostrarBloqueoConductor = false;
      _mensajeError = null;
    });

    try {
      final nuevaSesion =
          await ref.read(proveedorSesion.notifier).alternarPerfil(rolDestino);
      if (!mounted) return;
      context.go(
        nuevaSesion.rolActivo == RolUsuario.conductorParticular
            ? RutasApp.panelConductorParticular
            : RutasApp.panelPasajero,
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() {
        _mensajeError = e.mensaje;
        if (e.codigoInterno == 'CONDUCTOR_NO_APROBADO') {
          _mostrarBloqueoConductor = true;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _cambiando = false);
      }
    }
  }

  TonoInsigniaEstado _tonoEstadoConductor(EstadoConductorParticular estado) {
    switch (estado) {
      case EstadoConductorParticular.aprobado:
        return TonoInsigniaEstado.activo;
      case EstadoConductorParticular.pendiente:
        return TonoInsigniaEstado.pendiente;
      case EstadoConductorParticular.rechazado:
        return TonoInsigniaEstado.alerta;
      case EstadoConductorParticular.noSolicitado:
        return TonoInsigniaEstado.informativo;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sesion = ref.watch(proveedorSesion);
    final usuario = sesion?.usuario;
    if (sesion == null || usuario == null) {
      return const SizedBox.shrink();
    }

    final rolActual = sesion.rolActivo == RolUsuario.conductorParticular
        ? RolUsuario.conductorParticular
        : RolUsuario.pasajero;
    final estadoConductor = usuario.estadoConductorParticular;
    final motivoRechazo = sesion.solicitudParticular?.motivoRechazo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Modo de operación',
              style: tema.textTheme.titleMedium,
            ),
            InsigniaEstado(
              texto: 'Conductor: ${estadoConductor.etiquetaVisible}',
              tono: _tonoEstadoConductor(estadoConductor),
            ),
          ],
        ),
        const SizedBox(height: 10),
        BarraSegmentadaBusveeret<RolUsuario>(
          opciones: const [
            OpcionSegmentada(
              valor: RolUsuario.pasajero,
              etiqueta: 'Pasajero',
            ),
            OpcionSegmentada(
              valor: RolUsuario.conductorParticular,
              etiqueta: 'Conductor particular',
            ),
          ],
          valorSeleccionado: rolActual,
          alSeleccionar: _seleccionarRol,
        ),
        if (_cambiando) ...[
          const SizedBox(height: 10),
          const LinearProgressIndicator(minHeight: 2.5),
        ],
        if (_mensajeError != null) ...[
          const SizedBox(height: 12),
          Text(
            _mensajeError!,
            style: tema.textTheme.bodyMedium?.copyWith(
              color: ColoresBusveeret.alertaRoja,
            ),
          ),
        ],
        if (_mostrarBloqueoConductor ||
            estadoConductor == EstadoConductorParticular.pendiente ||
            estadoConductor == EstadoConductorParticular.rechazado) ...[
          const SizedBox(height: 14),
          _PanelEstadoHabilitacion(
            estado: estadoConductor,
            motivoRechazo: motivoRechazo,
            cantidadDocumentosEnviados:
                sesion.solicitudParticular?.documentos.length ?? 0,
            alAbrirCertificados: () =>
                context.push(RutasApp.certificadosParticular),
          ),
        ],
      ],
    );
  }
}

class _PanelEstadoHabilitacion extends StatelessWidget {
  const _PanelEstadoHabilitacion({
    required this.estado,
    required this.motivoRechazo,
    required this.cantidadDocumentosEnviados,
    required this.alAbrirCertificados,
  });

  final EstadoConductorParticular estado;
  final String? motivoRechazo;
  final int cantidadDocumentosEnviados;
  final VoidCallback alAbrirCertificados;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Color colorBorde;
    final Color colorFondo;
    final String titulo;
    final String detalle;
    final String? etiquetaBoton;

    switch (estado) {
      case EstadoConductorParticular.pendiente:
        colorBorde = ColoresBusveeret.turnoAmbar.withValues(alpha: 0.4);
        colorFondo = ColoresBusveeret.turnoAmbarFondo;
        titulo = 'Certificados en revisión';
        detalle =
            'SuperAdmin está verificando tus $cantidadDocumentosEnviados documentos. Apenas queden aprobados podrás publicar rutas particulares.';
        etiquetaBoton = null;
      case EstadoConductorParticular.rechazado:
        colorBorde = ColoresBusveeret.alertaRoja.withValues(alpha: 0.4);
        colorFondo = ColoresBusveeret.alertaRojaFondo;
        titulo = 'Solicitud rechazada por SuperAdmin';
        detalle = motivoRechazo != null && motivoRechazo!.isNotEmpty
            ? 'Motivo: $motivoRechazo'
            : 'Revisa la legibilidad y vigencia de tus documentos para volver a enviarlos.';
        etiquetaBoton = 'Corregir y subir certificados';
      case EstadoConductorParticular.noSolicitado:
        colorBorde = ColoresBusveeret.bordeClaro;
        colorFondo = ColoresBusveeret.superficieClara;
        titulo = 'Activa tu perfil de conductor particular';
        detalle =
            'Para operar rutas particulares debes subir licencia, SOAT, tarjeta de propiedad, antecedentes y foto para aprobación de SuperAdmin.';
        etiquetaBoton = 'Subir certificados';
      case EstadoConductorParticular.aprobado:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: tema.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(detalle, style: tema.textTheme.bodyMedium),
          if (etiquetaBoton != null) ...[
            const SizedBox(height: 14),
            BotonAccionBusveeret(
              etiqueta: etiquetaBoton,
              icono: Icons.upload_file_rounded,
              alPresionar: alAbrirCertificados,
            ),
          ],
        ],
      ),
    );
  }
}
