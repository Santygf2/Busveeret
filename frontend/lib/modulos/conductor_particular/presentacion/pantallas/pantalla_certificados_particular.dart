import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../datos/selector_archivo_certificado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../autenticacion/modelos/modelos_autenticacion.dart';

/// Flujo de carga de los 5 certificados obligatorios para aprobar un Conductor Particular:
/// licencia, SOAT, tarjeta de propiedad, antecedentes y foto.
class PantallaCertificadosParticular extends ConsumerStatefulWidget {
  const PantallaCertificadosParticular({super.key});

  @override
  ConsumerState<PantallaCertificadosParticular> createState() =>
      _PantallaCertificadosParticularState();
}

class _PantallaCertificadosParticularState
    extends ConsumerState<PantallaCertificadosParticular> {
  final Map<TipoCertificadoParticular, ArchivoCertificadoLocal> _archivos = {};
  bool _enviando = false;
  String? _error;

  Future<void> _adjuntarDocumento(TipoCertificadoParticular tipo) async {
    setState(() => _error = null);
    try {
      final selector = ref.read(proveedorSelectorArchivoCertificado);
      final archivo = await selector.seleccionarArchivo(tipo);
      if (archivo == null || !mounted) return;
      setState(() {
        _archivos[tipo] = archivo;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'No se pudo leer el archivo seleccionado. Intenta con otra imagen.';
      });
    }
  }

  Future<void> _enviarCertificados() async {
    final faltantes = TipoCertificadoParticular.values
        .where((tipo) => !_archivos.containsKey(tipo))
        .toList();
    if (faltantes.isNotEmpty) {
      setState(() {
        _error =
            'Adjunta los 5 certificados obligatorios. Falta: ${faltantes.first.titulo}.';
      });
      return;
    }

    setState(() {
      _enviando = true;
      _error = null;
    });

    try {
      await ref
          .read(proveedorSesion.notifier)
          .enviarSolicitudConductorParticular(_archivos);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Certificados enviados a revisión. SuperAdmin validará tu solicitud.',
          ),
        ),
      );
      context.go(RutasApp.panelPasajero);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _enviando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sesion = ref.watch(proveedorSesion);
    final motivoRechazo = sesion?.solicitudParticular?.motivoRechazo;
    final total = TipoCertificadoParticular.values.length;
    final cargados = _archivos.length;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver al panel',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Certificados de conductor'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: '$cargados de $total listos',
                      tono: cargados == total
                          ? TonoInsigniaEstado.activo
                          : TonoInsigniaEstado.informativo,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Sube tus documentos de verificación',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'SuperAdmin revisará cada documento antes de habilitar tu panel de conductor particular.',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  if (motivoRechazo != null && motivoRechazo.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ColoresBusveeret.alertaRojaFondo,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ColoresBusveeret.alertaRoja
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        'Corrección solicitada: $motivoRechazo',
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: ColoresBusveeret.alertaRoja,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  LinearProgressIndicator(
                    value: cargados / total,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 18),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: ColoresBusveeret.alertaRoja,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  for (var i = 0; i < total; i++) ...[
                    _FilaCertificado(
                      numero: i + 1,
                      tipo: TipoCertificadoParticular.values[i],
                      archivo: _archivos[TipoCertificadoParticular.values[i]],
                      deshabilitado: _enviando,
                      alAdjuntar: () => _adjuntarDocumento(
                        TipoCertificadoParticular.values[i],
                      ),
                    ),
                    if (i < total - 1) const Divider(),
                  ],
                  const SizedBox(height: 24),
                  BotonAccionBusveeret(
                    etiqueta: 'Enviar a revisión',
                    icono: Icons.verified_user_outlined,
                    cargando: _enviando,
                    alPresionar: _enviarCertificados,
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

class _FilaCertificado extends StatelessWidget {
  const _FilaCertificado({
    required this.numero,
    required this.tipo,
    required this.archivo,
    required this.deshabilitado,
    required this.alAdjuntar,
  });

  final int numero;
  final TipoCertificadoParticular tipo;
  final ArchivoCertificadoLocal? archivo;
  final bool deshabilitado;
  final VoidCallback alAdjuntar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cargado = archivo != null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cargado
                  ? ColoresBusveeret.operacionVerdeFondo
                  : tema.colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: cargado
                    ? ColoresBusveeret.operacionVerde
                    : tema.colorScheme.outline,
              ),
            ),
            child: cargado
                ? const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: ColoresBusveeret.operacionVerde,
                  )
                : Text(
                    '$numero',
                    style: TipografiaBusveeret.credencialTabular(
                      color: ColoresBusveeret.tintaSecundaria,
                      tamano: 15,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tipo.titulo, style: tema.textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(
                  cargado ? archivo!.nombreArchivo : tipo.descripcion,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: cargado
                        ? ColoresBusveeret.operacionVerde
                        : tema.textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: deshabilitado ? null : alAdjuntar,
            style: OutlinedButton.styleFrom(
              foregroundColor: tema.colorScheme.primary,
              side: BorderSide(color: tema.colorScheme.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            child: Text(cargado ? 'Cambiar' : 'Adjuntar'),
          ),
        ],
      ),
    );
  }
}
