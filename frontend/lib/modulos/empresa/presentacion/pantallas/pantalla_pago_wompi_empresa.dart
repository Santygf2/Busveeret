import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../autenticacion/modelos/modelos_autenticacion.dart';
import '../../datos/enlace/abrir_enlace.dart';
import '../../datos/repositorio_empresas.dart';
import '../../dominio/mensajes_error_empresa.dart';
import '../../dominio/vigencia_suscripcion.dart';
import '../../modelos/modelos_wompi.dart';
import '../widgets/aviso_empresa.dart';
import '../widgets/letrero_codigo_empresa.dart';
import '../widgets/movimiento_empresa.dart';
import '../widgets/progreso_suscripcion.dart';
import '../widgets/recibo_plan_wompi.dart';

/// Pantalla de compra y suscripción Wompi (COP) para Empresas de Bus.
class PantallaPagoWompiEmpresa extends ConsumerStatefulWidget {
  const PantallaPagoWompiEmpresa({super.key});

  @override
  ConsumerState<PantallaPagoWompiEmpresa> createState() =>
      _PantallaPagoWompiEmpresaState();
}

class _PantallaPagoWompiEmpresaState
    extends ConsumerState<PantallaPagoWompiEmpresa> {
  static const int _tarifaMensualCop = 150000;
  static const Duration _intervaloVerificacion = Duration(seconds: 5);

  EstadoEmpresaDetalle? _detalle;
  CheckoutWompi? _checkoutActivo;
  bool _cargando = true;
  bool _procesandoPago = false;
  bool _renovando = false;
  String? _error;
  Timer? _verificacion;
  final GlobalKey _llaveCheckout = GlobalKey();
  late final AppLifecycleListener _cicloVida;

  @override
  void initState() {
    super.initState();
    _cargarEstadoEmpresa();
    // Al volver de Wompi se verifica enseguida, sin esperar el temporizador.
    _cicloVida = AppLifecycleListener(
      onHide: () => _verificacion?.cancel(),
      onShow: () {
        if (_checkoutActivo == null) return;
        _cargarEstadoEmpresa(automatica: true);
        _vigilarPago();
      },
    );
  }

  @override
  void dispose() {
    _cicloVida.dispose();
    _verificacion?.cancel();
    super.dispose();
  }

  /// Wompi avisa al backend, no a la app: mientras se espera el pago hay que
  /// preguntar. En modo simulado lo resuelven los botones de Sandbox.
  void _vigilarPago() {
    _verificacion?.cancel();
    if (ConfiguracionEntorno.usarModoSimulado) return;
    _verificacion = Timer.periodic(
      _intervaloVerificacion,
      (_) => _cargarEstadoEmpresa(automatica: true),
    );
  }

  /// En un celular el resultado queda debajo del recibo: se acerca a la vista
  /// para que se note que el botón respondió.
  void _mostrarCheckout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destino = _llaveCheckout.currentContext;
      if (!mounted || destino == null) return;
      Scrollable.ensureVisible(
        destino,
        alignment: 0.3,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: const Cubic(0.77, 0, 0.175, 1),
      );
    });
  }

  void _aplicarDetalle(EstadoEmpresaDetalle detalle) {
    _detalle = detalle;
    final referencia = _checkoutActivo?.referenciaPago;
    if (referencia == null) return;
    final resuelto = detalle.suscripciones.any(
      (s) => s.referenciaPago == referencia && s.estado != 'pendiente',
    );
    if (resuelto) {
      _checkoutActivo = null;
      _verificacion?.cancel();
      _terminarRenovacion(detalle, referencia);
    }
  }

  /// Si el pago fue rechazado se sigue renovando, para poder reintentar.
  void _terminarRenovacion(EstadoEmpresaDetalle detalle, String referencia) {
    if (detalle.suscripciones.any(
      (s) => s.referenciaPago == referencia && s.estado == 'aprobada',
    )) {
      _renovando = false;
    }
  }

  void _abrirWompi(String url) {
    if (abrirEnlace(url)) return;
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Enlace de pago copiado. Pégalo en tu navegador.'),
      ),
    );
  }

  Future<void> _cargarEstadoEmpresa({bool automatica = false}) async {
    if (!automatica) {
      setState(() {
        _cargando = _detalle == null;
        _error = null;
      });
    }

    try {
      final sesion = ref.read(proveedorSesion);
      final detalle = await ref
          .read(proveedorRepositorioEmpresas)
          .obtenerMiEmpresa(empresaFallback: sesion?.empresa);
      if (!mounted) return;
      ref.read(proveedorSesion.notifier).actualizarEmpresa(detalle.empresa);
      setState(() => _aplicarDetalle(detalle));
    } on ExcepcionApi catch (e) {
      if (!mounted || automatica) return;
      setState(() => _error = e.mensajeClaro);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _iniciarCheckout() async {
    final empresa = _detalle?.empresa ?? ref.read(proveedorSesion)?.empresa;
    if (empresa == null) return;

    setState(() {
      _procesandoPago = true;
      _error = null;
    });

    try {
      final checkout = await ref
          .read(proveedorRepositorioEmpresas)
          .iniciarCheckoutWompi(empresa: empresa, montoCop: _tarifaMensualCop);
      final detalle = await ref
          .read(proveedorRepositorioEmpresas)
          .obtenerMiEmpresa(empresaFallback: empresa);
      if (!mounted) return;
      setState(() {
        _checkoutActivo = checkout;
        _detalle = detalle;
      });
      _mostrarCheckout();
      _vigilarPago();
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensajeClaro);
    } finally {
      if (mounted) {
        setState(() => _procesandoPago = false);
      }
    }
  }

  Future<void> _simularRespuestaWompi({required bool aprobada}) async {
    final referencia = _checkoutActivo?.referenciaPago;
    if (referencia == null) return;

    setState(() {
      _procesandoPago = true;
      _error = null;
    });

    try {
      final repositorio = ref.read(proveedorRepositorioEmpresas);
      final detalle = aprobada
          ? await repositorio.simularConfirmacionWompi(
              referenciaPago: referencia,
            )
          : await repositorio.simularRechazoWompi(referenciaPago: referencia);
      if (!mounted) return;
      ref.read(proveedorSesion.notifier).actualizarEmpresa(detalle.empresa);
      setState(() {
        _detalle = detalle;
        _checkoutActivo = null;
        _terminarRenovacion(detalle, referencia);
      });
      if (aprobada) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Suscripción Wompi activada. Ya puedes operar tu flota de buses.',
            ),
          ),
        );
      }
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensajeClaro);
    } finally {
      if (mounted) {
        setState(() => _procesandoPago = false);
      }
    }
  }

  void _copiarCodigo(String codigo) {
    Clipboard.setData(ClipboardData(text: codigo));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Código de empresa copiado.')));
  }

  Future<void> _cerrarSesion() async {
    await ref.read(proveedorSesion.notifier).cerrarSesion();
    if (mounted) context.go(RutasApp.acceso);
  }

  TonoInsigniaEstado _tonoEstado(EstadoSuscripcionEmpresa estado) {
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

  EtapaPagoEmpresa _etapa(bool estaActiva, List<SuscripcionResumen> lista) {
    if (estaActiva && !_renovando) return EtapaPagoEmpresa.activa;
    if (_checkoutActivo != null) return EtapaPagoEmpresa.enProceso;
    const fallidos = {'rechazada', 'anulada', 'error'};
    if (lista.isNotEmpty && fallidos.contains(lista.first.estado)) {
      return EtapaPagoEmpresa.rechazado;
    }
    return EtapaPagoEmpresa.sinPagar;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final empresa = _detalle?.empresa ?? ref.watch(proveedorSesion)?.empresa;
    final suscripciones =
        _detalle?.suscripciones ?? const <SuscripcionResumen>[];
    final ahora = DateTime.now();
    final estaActiva = empresa?.operativa(ahora) ?? false;
    final vencida = empresa?.vencida(ahora) ?? false;
    final etapa = _etapa(estaActiva, suscripciones);
    final estado = vencida
        ? EstadoSuscripcionEmpresa.vencida
        : empresa?.estadoSuscripcion;
    final (titulo, explicacion) = switch ((estaActiva, vencida)) {
      _ when _renovando => (
        'Renueva tu suscripción',
        'Los días que te quedan no se pierden: el mes nuevo se suma al final.',
      ),
      (true, _) => (
        'Suscripción empresarial activa',
        'Tu empresa y tus conductores de bus ya tienen acceso habilitado.',
      ),
      (_, true) => (
        'Tu suscripción venció',
        'Tus conductores no pueden entrar hasta que renueves el pago mensual.',
      ),
      _ => (
        'Activa tu suscripción con Wompi',
        'Un pago mensual habilita el panel de flota y el acceso de tus conductores.',
      ),
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EncabezadoMarcaBusveeret(
                    accionDerecha: empresa != null
                        ? InsigniaEstado(
                            texto: estado!.etiquetaVisible,
                            tono: _tonoEstado(estado),
                          )
                        : null,
                  ),
                  const SizedBox(height: 26),
                  Text(titulo, style: tema.textTheme.displaySmall),
                  const SizedBox(height: 8),
                  Text(
                    explicacion,
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 22),
                  ProgresoSuscripcion(etapa: etapa),
                  const SizedBox(height: 24),
                  if (_cargando)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (empresa != null) ...[
                    Text(empresa.razonSocial, style: tema.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'NIT ${empresa.nit}',
                      style: TipografiaBusveeret.credencialTabular(
                        color: ColoresBusveeret.tintaClaraSecundaria,
                        tamano: 15,
                      ),
                    ),
                    const SizedBox(height: 14),
                    LetreroCodigoEmpresa(
                      codigo: empresa.codigoEmpresa,
                      encendido: estaActiva,
                      alCopiar: () => _copiarCodigo(empresa.codigoEmpresa),
                    ),
                    const SizedBox(height: 18),
                    if (_error != null) ...[
                      AvisoEmpresa(texto: _error!),
                      const SizedBox(height: 14),
                    ],
                    if (estaActiva && !_renovando)
                      ..._construirActiva(empresa)
                    else
                      ..._construirPendiente(etapa),
                    // Quien ya operaba no debe quedar atrapado en el pago.
                    if ((_renovando || vencida) && _checkoutActivo == null) ...[
                      const SizedBox(height: 10),
                      BotonAccionBusveeret(
                        etiqueta: 'Volver al panel',
                        variante: VarianteBotonBusveeret.secundario,
                        icono: Icons.dashboard_outlined,
                        alPresionar: () => context.go(RutasApp.panelEmpresa),
                      ),
                    ],
                    if (suscripciones.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text(
                        'Historial de pagos',
                        style: tema.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      for (var i = 0; i < suscripciones.length; i++) ...[
                        _FilaSuscripcion(suscripcion: suscripciones[i]),
                        if (i < suscripciones.length - 1)
                          const Divider(height: 1),
                      ],
                    ],
                  ],
                  const SizedBox(height: 28),
                  BotonAccionBusveeret(
                    etiqueta: 'Cerrar sesión',
                    variante: VarianteBotonBusveeret.secundario,
                    icono: Icons.logout_rounded,
                    alPresionar: _cerrarSesion,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _construirActiva(EmpresaResumen empresa) {
    final tema = Theme.of(context);
    final vigencia = empresa.suscripcionVigenteHasta;
    return [
      if (vigencia != null) ...[
        Row(
          children: [
            const Icon(
              Icons.event_available_rounded,
              size: 18,
              color: ColoresBusveeret.operacionVerde,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Vigente hasta el ${FechasEmpresa.larga(vigencia)}',
                style: tema.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      PresionableEmpresa(
        child: BotonAccionBusveeret(
          etiqueta: 'Ir al panel empresarial',
          icono: Icons.dashboard_outlined,
          alPresionar: () => context.go(RutasApp.panelEmpresa),
        ),
      ),
      const SizedBox(height: 10),
      BotonAccionBusveeret(
        etiqueta: 'Renovar por un mes más',
        variante: VarianteBotonBusveeret.secundario,
        icono: Icons.autorenew_rounded,
        alPresionar: () => setState(() => _renovando = true),
      ),
    ];
  }

  List<Widget> _construirPendiente(EtapaPagoEmpresa etapa) {
    final checkout = _checkoutActivo;
    return [
      if (etapa == EtapaPagoEmpresa.rechazado) ...[
        const AvisoEmpresa(
          texto: 'Wompi rechazó el pago. Revisa los datos del medio de pago o usa otro, y vuelve a intentarlo.',
        ),
        const SizedBox(height: 14),
      ],
      const ReciboPlanWompi(montoCop: _tarifaMensualCop),
      const SizedBox(height: 16),
      if (checkout == null)
        PresionableEmpresa(
          child: BotonAccionBusveeret(
            etiqueta: etapa == EtapaPagoEmpresa.rechazado
                ? 'Reintentar pago con Wompi'
                : 'Pagar con Wompi',
            icono: Icons.payments_outlined,
            cargando: _procesandoPago,
            alPresionar: _iniciarCheckout,
          ),
        )
      else ...[
        _ResumenCheckoutWompi(key: _llaveCheckout, checkout: checkout),
        const SizedBox(height: 14),
        if (ConfiguracionEntorno.usarModoSimulado) ...[
          _PanelSandbox(
            procesando: _procesandoPago,
            alAprobar: () => _simularRespuestaWompi(aprobada: true),
            alRechazar: () => _simularRespuestaWompi(aprobada: false),
          ),
          const SizedBox(height: 10),
        ] else ...[
          PresionableEmpresa(
            child: BotonAccionBusveeret(
              etiqueta: puedeAbrirEnlaces
                  ? 'Abrir Wompi para pagar'
                  : 'Copiar enlace de pago',
              icono: puedeAbrirEnlaces
                  ? Icons.open_in_new_rounded
                  : Icons.link_rounded,
              alPresionar: () => _abrirWompi(checkout.urlCheckout),
            ),
          ),
          const SizedBox(height: 10),
        ],
        BotonAccionBusveeret(
          etiqueta: 'Verificar estado de pago',
          variante: VarianteBotonBusveeret.secundario,
          icono: Icons.refresh_rounded,
          cargando: _procesandoPago,
          alPresionar: _cargarEstadoEmpresa,
        ),
      ],
    ];
  }
}

class _ResumenCheckoutWompi extends StatelessWidget {
  const _ResumenCheckoutWompi({super.key, required this.checkout});

  final CheckoutWompi checkout;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColoresBusveeret.turnoAmbarFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ColoresBusveeret.turnoAmbar.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.hourglass_top_rounded,
              size: 19,
              color: ColoresBusveeret.turnoAmbar,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Checkout Wompi generado',
                  style: tema.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Esperando la confirmación de Wompi por ${ValidadoresFormulario.formatearCop(checkout.montoCop)}.',
                  style: tema.textTheme.bodyMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  checkout.referenciaPago,
                  style: TipografiaBusveeret.credencialTabular(
                    color: tema.colorScheme.onSurface,
                    tamano: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Controles solo visibles en modo simulado para probar las respuestas de Wompi.
class _PanelSandbox extends StatelessWidget {
  const _PanelSandbox({
    required this.procesando,
    required this.alAprobar,
    required this.alRechazar,
  });

  final bool procesando;
  final VoidCallback alAprobar;
  final VoidCallback alRechazar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Modo de pruebas Sandbox', style: tema.textTheme.labelMedium),
          const SizedBox(height: 10),
          PresionableEmpresa(
            child: BotonAccionBusveeret(
              etiqueta: 'Confirmar pago aprobado (Sandbox)',
              icono: Icons.verified_outlined,
              cargando: procesando,
              alPresionar: alAprobar,
            ),
          ),
          const SizedBox(height: 8),
          BotonAccionBusveeret(
            etiqueta: 'Simular pago rechazado (Sandbox)',
            variante: VarianteBotonBusveeret.secundario,
            icono: Icons.block_rounded,
            cargando: procesando,
            alPresionar: alRechazar,
          ),
        ],
      ),
    );
  }
}

class _FilaSuscripcion extends StatelessWidget {
  const _FilaSuscripcion({required this.suscripcion});

  final SuscripcionResumen suscripcion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (texto, tono) = switch (suscripcion.estado) {
      'aprobada' => ('Aprobada', TonoInsigniaEstado.activo),
      'rechazada' => ('Rechazada', TonoInsigniaEstado.alerta),
      'anulada' => ('Anulada', TonoInsigniaEstado.alerta),
      'error' => ('Con error', TonoInsigniaEstado.alerta),
      _ => ('Pendiente', TonoInsigniaEstado.pendiente),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  suscripcion.referenciaPago,
                  overflow: TextOverflow.ellipsis,
                  style: TipografiaBusveeret.credencialTabular(
                    color: tema.colorScheme.onSurface,
                    tamano: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  ValidadoresFormulario.formatearCop(suscripcion.montoCop),
                  style: tema.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          InsigniaEstado(texto: texto, tono: tono),
        ],
      ),
    );
  }
}
