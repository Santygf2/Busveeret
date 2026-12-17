import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/barra_segmentada_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../autenticacion/modelos/modelos_autenticacion.dart';
import '../../datos/repositorio_superadmin.dart';

enum _SeccionSuperAdmin {
  conductores,
  empresas,
}

/// Panel administrativo in-app de SuperAdmin para:
/// - Revisar, aprobar y rechazar (con motivo obligatorio) Conductores Particulares.
/// - Auditar empresas registradas, suspender con justificación y reactivar.
class PantallaPanelSuperAdmin extends ConsumerStatefulWidget {
  const PantallaPanelSuperAdmin({super.key});

  @override
  ConsumerState<PantallaPanelSuperAdmin> createState() =>
      _PantallaPanelSuperAdminState();
}

class _PantallaPanelSuperAdminState
    extends ConsumerState<PantallaPanelSuperAdmin> {
  _SeccionSuperAdmin _seccionActiva = _SeccionSuperAdmin.conductores;
  EstadoSolicitudAprobacion? _filtroSolicitudes;

  List<SolicitudAprobacion> _solicitudes = const [];
  List<EmpresaResumen> _empresas = const [];
  bool _cargando = true;
  bool _procesandoAccion = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final repo = ref.read(proveedorRepositorioSuperAdmin);
      final solicitudes = await repo.listarSolicitudesConductores(
        estado: _filtroSolicitudes,
      );
      final empresas = await repo.listarEmpresas();
      if (!mounted) return;
      setState(() {
        _solicitudes = solicitudes;
        _empresas = empresas;
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _aprobarSolicitud(SolicitudAprobacion solicitud) async {
    setState(() {
      _procesandoAccion = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioSuperAdmin)
          .aprobarSolicitud(solicitud.id);
      await _cargarDatos();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Conductor particular aprobado correctamente.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesandoAccion = false);
      }
    }
  }

  Future<void> _rechazarSolicitud(SolicitudAprobacion solicitud) async {
    final motivo = await _pedirMotivoObligatorio(
      titulo: 'Rechazar solicitud',
      descripcion:
          'Indica claramente qué documento está vencido o ilegible para que el conductor pueda corregirlo.',
      etiquetaCampo: 'Motivo de rechazo',
      sugerencia: 'El SOAT cargado se encuentra vencido.',
      etiquetaConfirmar: 'Confirmar rechazo',
    );
    if (motivo == null) return;

    setState(() {
      _procesandoAccion = true;
      _error = null;
    });
    try {
      await ref.read(proveedorRepositorioSuperAdmin).rechazarSolicitud(
            solicitudId: solicitud.id,
            motivoRechazo: motivo,
          );
      await _cargarDatos();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solicitud rechazada y motivo registrado.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesandoAccion = false);
      }
    }
  }

  Future<void> _suspenderEmpresa(EmpresaResumen empresa) async {
    final motivo = await _pedirMotivoObligatorio(
      titulo: 'Suspender empresa',
      descripcion:
          'Esta acción bloquea el dashboard de ${empresa.razonSocial} y el acceso de todos sus conductores.',
      etiquetaCampo: 'Justificación de suspensión',
      sugerencia: 'Incumplimiento de términos y documentación vencida.',
      etiquetaConfirmar: 'Suspender empresa',
    );
    if (motivo == null) return;

    setState(() {
      _procesandoAccion = true;
      _error = null;
    });
    try {
      await ref.read(proveedorRepositorioSuperAdmin).suspenderEmpresa(
            empresaId: empresa.id,
            motivo: motivo,
          );
      await _cargarDatos();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Empresa ${empresa.razonSocial} suspendida.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesandoAccion = false);
      }
    }
  }

  Future<void> _reactivarEmpresa(EmpresaResumen empresa) async {
    setState(() {
      _procesandoAccion = true;
      _error = null;
    });
    try {
      await ref
          .read(proveedorRepositorioSuperAdmin)
          .reactivarEmpresa(empresa.id);
      await _cargarDatos();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Empresa ${empresa.razonSocial} reactivada.'),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesandoAccion = false);
      }
    }
  }

  Future<String?> _pedirMotivoObligatorio({
    required String titulo,
    required String descripcion,
    required String etiquetaCampo,
    required String sugerencia,
    required String etiquetaConfirmar,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _DialogoMotivoObligatorio(
        titulo: titulo,
        descripcion: descripcion,
        etiquetaCampo: etiquetaCampo,
        sugerencia: sugerencia,
        etiquetaConfirmar: etiquetaConfirmar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: 'SuperAdmin',
                      tono: TonoInsigniaEstado.activo,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'Aprobaciones y control de flota',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Revisa certificados de conductores particulares y supervisa el estado de suscripción de las empresas.',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 20),
                  BarraSegmentadaBusveeret<_SeccionSuperAdmin>(
                    opciones: const [
                      OpcionSegmentada(
                        valor: _SeccionSuperAdmin.conductores,
                        etiqueta: 'Conductores',
                      ),
                      OpcionSegmentada(
                        valor: _SeccionSuperAdmin.empresas,
                        etiqueta: 'Empresas',
                      ),
                    ],
                    valorSeleccionado: _seccionActiva,
                    alSeleccionar: (seccion) =>
                        setState(() => _seccionActiva = seccion),
                  ),
                  const SizedBox(height: 18),
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: ColoresBusveeret.alertaRoja,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_cargando) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else if (_seccionActiva ==
                      _SeccionSuperAdmin.conductores) ...[
                    _construirSeccionConductores(context),
                  ] else ...[
                    _construirSeccionEmpresas(context),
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
    );
  }

  Widget _construirSeccionConductores(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: _filtroSolicitudes == null,
              onSelected: (_) {
                setState(() => _filtroSolicitudes = null);
                _cargarDatos();
              },
            ),
            ChoiceChip(
              label: const Text('Pendientes'),
              selected:
                  _filtroSolicitudes == EstadoSolicitudAprobacion.pendiente,
              onSelected: (_) {
                setState(
                  () => _filtroSolicitudes = EstadoSolicitudAprobacion.pendiente,
                );
                _cargarDatos();
              },
            ),
            ChoiceChip(
              label: const Text('Aprobadas'),
              selected:
                  _filtroSolicitudes == EstadoSolicitudAprobacion.aprobada,
              onSelected: (_) {
                setState(
                  () => _filtroSolicitudes = EstadoSolicitudAprobacion.aprobada,
                );
                _cargarDatos();
              },
            ),
            ChoiceChip(
              label: const Text('Rechazadas'),
              selected:
                  _filtroSolicitudes == EstadoSolicitudAprobacion.rechazada,
              onSelected: (_) {
                setState(
                  () => _filtroSolicitudes = EstadoSolicitudAprobacion.rechazada,
                );
                _cargarDatos();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(),
        if (_solicitudes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No hay solicitudes de conductores en este filtro.',
              style: tema.textTheme.bodyMedium,
            ),
          )
        else
          for (var i = 0; i < _solicitudes.length; i++) ...[
            _ItemSolicitudConductor(
              solicitud: _solicitudes[i],
              procesando: _procesandoAccion,
              alAprobar: () => _aprobarSolicitud(_solicitudes[i]),
              alRechazar: () => _rechazarSolicitud(_solicitudes[i]),
            ),
            if (i < _solicitudes.length - 1) const Divider(),
          ],
      ],
    );
  }

  Widget _construirSeccionEmpresas(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        if (_empresas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No hay empresas registradas todavía.',
              style: tema.textTheme.bodyMedium,
            ),
          )
        else
          for (var i = 0; i < _empresas.length; i++) ...[
            _ItemAuditoriaEmpresa(
              empresa: _empresas[i],
              procesando: _procesandoAccion,
              alSuspender: () => _suspenderEmpresa(_empresas[i]),
              alReactivar: () => _reactivarEmpresa(_empresas[i]),
            ),
            if (i < _empresas.length - 1) const Divider(),
          ],
      ],
    );
  }
}

class _ItemSolicitudConductor extends StatelessWidget {
  const _ItemSolicitudConductor({
    required this.solicitud,
    required this.procesando,
    required this.alAprobar,
    required this.alRechazar,
  });

  final SolicitudAprobacion solicitud;
  final bool procesando;
  final VoidCallback alAprobar;
  final VoidCallback alRechazar;

  TonoInsigniaEstado _tono(EstadoSolicitudAprobacion estado) {
    switch (estado) {
      case EstadoSolicitudAprobacion.aprobada:
        return TonoInsigniaEstado.activo;
      case EstadoSolicitudAprobacion.pendiente:
        return TonoInsigniaEstado.pendiente;
      case EstadoSolicitudAprobacion.rechazada:
        return TonoInsigniaEstado.alerta;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pendiente = solicitud.estado == EstadoSolicitudAprobacion.pendiente;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Solicitud ${solicitud.id}',
                style: tema.textTheme.titleMedium,
              ),
              InsigniaEstado(
                texto: solicitud.estado.etiquetaVisible,
                tono: _tono(solicitud.estado),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Aspirante: ${solicitud.usuarioId}',
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: solicitud.documentos
                .map(
                  (doc) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: ColoresBusveeret.superficieClara,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ColoresBusveeret.bordeClaro),
                    ),
                    child: Text(
                      '${doc.tipo}: ${doc.nombreArchivo}',
                      style: tema.textTheme.labelMedium,
                    ),
                  ),
                )
                .toList(),
          ),
          if (solicitud.motivoRechazo != null &&
              solicitud.motivoRechazo!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Motivo: ${solicitud.motivoRechazo}',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.alertaRoja,
              ),
            ),
          ],
          if (pendiente) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: BotonAccionBusveeret(
                    etiqueta: 'Aprobar',
                    cargando: procesando,
                    alPresionar: alAprobar,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BotonAccionBusveeret(
                    etiqueta: 'Rechazar',
                    variante: VarianteBotonBusveeret.peligro,
                    alPresionar: procesando ? null : alRechazar,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemAuditoriaEmpresa extends StatelessWidget {
  const _ItemAuditoriaEmpresa({
    required this.empresa,
    required this.procesando,
    required this.alSuspender,
    required this.alReactivar,
  });

  final EmpresaResumen empresa;
  final bool procesando;
  final VoidCallback alSuspender;
  final VoidCallback alReactivar;

  TonoInsigniaEstado _tono(EstadoSuscripcionEmpresa estado) {
    switch (estado) {
      case EstadoSuscripcionEmpresa.activa:
        return TonoInsigniaEstado.activo;
      case EstadoSuscripcionEmpresa.pendientePago:
        return TonoInsigniaEstado.pendiente;
      case EstadoSuscripcionEmpresa.vencida:
      case EstadoSuscripcionEmpresa.suspendida:
        return TonoInsigniaEstado.alerta;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final suspendida =
        empresa.estadoSuscripcion == EstadoSuscripcionEmpresa.suspendida;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(empresa.razonSocial, style: tema.textTheme.titleMedium),
              InsigniaEstado(
                texto: empresa.estadoSuscripcion.etiquetaVisible,
                tono: _tono(empresa.estadoSuscripcion),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'NIT ${empresa.nit}  |  Código ${empresa.codigoEmpresa}',
            style: TipografiaBusveeret.credencialTabular(
              color: ColoresBusveeret.tintaSecundaria,
              tamano: 14,
            ),
          ),
          const SizedBox(height: 2),
          Text(empresa.correo, style: tema.textTheme.bodyMedium),
          if (empresa.motivoSuspension != null &&
              empresa.motivoSuspension!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Motivo suspensión: ${empresa.motivoSuspension}',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: ColoresBusveeret.alertaRoja,
              ),
            ),
          ],
          const SizedBox(height: 12),
          BotonAccionBusveeret(
            etiqueta: suspendida ? 'Reactivar empresa' : 'Suspender empresa',
            variante: suspendida
                ? VarianteBotonBusveeret.primario
                : VarianteBotonBusveeret.peligro,
            cargando: procesando,
            alPresionar: suspendida ? alReactivar : alSuspender,
          ),
        ],
      ),
    );
  }
}

class _DialogoMotivoObligatorio extends StatefulWidget {
  const _DialogoMotivoObligatorio({
    required this.titulo,
    required this.descripcion,
    required this.etiquetaCampo,
    required this.sugerencia,
    required this.etiquetaConfirmar,
  });

  final String titulo;
  final String descripcion;
  final String etiquetaCampo;
  final String sugerencia;
  final String etiquetaConfirmar;

  @override
  State<_DialogoMotivoObligatorio> createState() =>
      _DialogoMotivoObligatorioState();
}

class _DialogoMotivoObligatorioState extends State<_DialogoMotivoObligatorio> {
  final _llave = GlobalKey<FormState>();
  final _controlador = TextEditingController();

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return AlertDialog(
      title: Text(widget.titulo, style: tema.textTheme.titleLarge),
      content: Form(
        key: _llave,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.descripcion, style: tema.textTheme.bodyMedium),
            const SizedBox(height: 14),
            CampoEntradaBusveeret(
              etiqueta: widget.etiquetaCampo,
              controlador: _controlador,
              textoSugerencia: widget.sugerencia,
              maximoLineas: 3,
              validador: ValidadoresFormulario.validarMotivoObligatorio,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_llave.currentState?.validate() ?? false) {
              Navigator.of(context).pop(_controlador.text.trim());
            }
          },
          style: FilledButton.styleFrom(
            backgroundColor: ColoresBusveeret.alertaRoja,
          ),
          child: Text(widget.etiquetaConfirmar),
        ),
      ],
    );
  }
}
