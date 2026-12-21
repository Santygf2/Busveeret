import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../reportes_ia/datos/repositorio_reportes_ia.dart';
import '../../../reportes_ia/modelos/modelos_reportes_ia.dart';

/// Apartado de Alertas colaborativas estilo Waze para la vista Pasajero.
///
/// Permite reportar incidentes en buses activos con validación espacio-temporal
/// (5 min / <= 30 m) y consultar las alertas vigentes en la ruta.
class PantallaAlertasWaze extends ConsumerStatefulWidget {
  const PantallaAlertasWaze({super.key});

  @override
  ConsumerState<PantallaAlertasWaze> createState() =>
      _PantallaAlertasWazeState();
}

class _PantallaAlertasWazeState extends ConsumerState<PantallaAlertasWaze> {
  static const String _rutaPrincipalId = 'ruta-e21';

  List<ReporteIncidente> _alertas = const [];
  bool _cargando = true;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarAlertas();
  }

  Future<void> _cargarAlertas() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final lista = await ref
          .read(proveedorRepositorioReportesIa)
          .listarReportesActivosRuta(_rutaPrincipalId);
      if (!mounted) return;
      setState(() => _alertas = lista);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _reportar(TipoIncidentePasajero tipo) async {
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ref.read(proveedorRepositorioReportesIa).reportarIncidentePasajero(
            viajeBusId: 'viaje-e21-01',
            rutaId: _rutaPrincipalId,
            tipo: tipo,
            latitud: 3.4480,
            longitud: -76.5325,
          );
      await _cargarAlertas();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reporte "${tipo.etiqueta}" registrado. Validando regla 5 min / 30 m.',
          ),
        ),
      );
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

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: 'Regla 5 min / 30 m',
                      tono: TonoInsigniaEstado.informativo,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Alertas en ruta',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Reporta novedades del bus en tiempo real. Las alertas de pasajeros se activan cuando se valida permanencia de 5 minutos en un radio de 30 metros.',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: TipoIncidentePasajero.values.map((tipo) {
                      return BotonAccionBusveeret(
                        etiqueta: 'Reportar: ${tipo.etiqueta}',
                        variante: VarianteBotonBusveeret.secundario,
                        icono: Icons.report_problem_outlined,
                        cargando: _enviando,
                        alPresionar: () => _reportar(tipo),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 22),
                  const Divider(),
                  const SizedBox(height: 16),
                  Text(
                    'Novedades recientes',
                    style: tema.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: ColoresBusveeret.alertaRoja,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_alertas.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: tema.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: tema.colorScheme.outline),
                      ),
                      child: Text(
                        'Sin incidentes activos en este momento. Las rutas circulan con normalidad.',
                        style: tema.textTheme.bodyMedium,
                      ),
                    )
                  else
                    for (final alerta in _alertas)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: tema.colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: tema.colorScheme.outline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  alerta.etiquetaTipo,
                                  style: tema.textTheme.titleMedium,
                                ),
                                InsigniaEstado(
                                  texto: alerta.estado.etiqueta,
                                  tono: alerta.estado ==
                                          EstadoReporteIncidente.activo
                                      ? TonoInsigniaEstado.alerta
                                      : TonoInsigniaEstado.pendiente,
                                ),
                              ],
                            ),
                            if (alerta.motivoResolucion != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                alerta.motivoResolucion!,
                                style: tema.textTheme.bodyMedium,
                              ),
                            ],
                          ],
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
