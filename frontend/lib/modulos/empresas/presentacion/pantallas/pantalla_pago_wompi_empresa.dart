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
import '../../datos/repositorio_empresas.dart';
import '../../modelos/modelos_wompi.dart';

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

  EstadoEmpresaDetalle? _detalle;
  CheckoutWompi? _checkoutActivo;
  bool _cargando = true;
  bool _procesandoPago = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarEstadoEmpresa();
  }

  Future<void> _cargarEstadoEmpresa() async {
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final sesion = ref.read(proveedorSesion);
      final detalle = await ref
          .read(proveedorRepositorioEmpresas)
          .obtenerMiEmpresa(empresaFallback: sesion?.empresa);
      if (!mounted) return;
      ref.read(proveedorSesion.notifier).actualizarEmpresa(detalle.empresa);
      setState(() => _detalle = detalle);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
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
          .iniciarCheckoutWompi(
            empresa: empresa,
            montoCop: _tarifaMensualCop,
          );
      final detalle = await ref
          .read(proveedorRepositorioEmpresas)
          .obtenerMiEmpresa(empresaFallback: empresa);
      if (!mounted) return;
      setState(() {
        _checkoutActivo = checkout;
        _detalle = detalle;
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesandoPago = false);
      }
    }
  }

  Future<void> _simularAprobacionWompi() async {
    final referencia = _checkoutActivo?.referenciaPago;
    if (referencia == null) return;

    setState(() {
      _procesandoPago = true;
      _error = null;
    });

    try {
      final detalle = await ref
          .read(proveedorRepositorioEmpresas)
          .simularConfirmacionWompi(referenciaPago: referencia);
      if (!mounted) return;
      ref.read(proveedorSesion.notifier).actualizarEmpresa(detalle.empresa);
      setState(() {
        _detalle = detalle;
        _checkoutActivo = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Suscripción Wompi activada. Ya puedes operar tu flota de buses.',
          ),
        ),
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _procesandoPago = false);
      }
    }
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final empresa = _detalle?.empresa ?? ref.watch(proveedorSesion)?.empresa;
    final suscripciones = _detalle?.suscripciones ?? const <SuscripcionResumen>[];
    final estaActiva =
        empresa?.estadoSuscripcion == EstadoSuscripcionEmpresa.activa;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EncabezadoMarcaBusveeret(
                    accionDerecha: empresa != null
                        ? InsigniaEstado(
                            texto: empresa.estadoSuscripcion.etiquetaVisible,
                            tono: _tonoEstado(empresa.estadoSuscripcion),
                          )
                        : null,
                  ),
                  const SizedBox(height: 26),
                  Text(
                    estaActiva
                        ? 'Suscripción empresarial activa'
                        : 'Activa tu suscripción con Wompi',
                    style: tema.textTheme.displaySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    estaActiva
                        ? 'Tu empresa y tus conductores de bus ya tienen acceso habilitado.'
                        : 'Completa el pago en pesos colombianos (COP) para habilitar el panel de flota y el acceso de tus conductores.',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: tema.textTheme.bodyMedium?.color,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_cargando) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else if (empresa != null) ...[
                    const Divider(),
                    const SizedBox(height: 18),
                    Text(empresa.razonSocial, style: tema.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'NIT ${empresa.nit}',
                      style: TipografiaBusveeret.credencialTabular(
                        color: ColoresBusveeret.tintaSecundaria,
                        tamano: 15,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ColoresBusveeret.superficieClara,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ColoresBusveeret.bordeClaro),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Código único de empresa',
                                  style: tema.textTheme.bodyMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  empresa.codigoEmpresa,
                                  style: TipografiaBusveeret.credencialTabular(
                                    color: tema.colorScheme.primary,
                                    tamano: 24,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: empresa.codigoEmpresa),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Código de empresa copiado.'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 17),
                            label: const Text('Copiar'),
                          ),
                        ],
                      ),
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
                    if (estaActiva) ...[
                      BotonAccionBusveeret(
                        etiqueta: 'Ir al panel empresarial',
                        icono: Icons.dashboard_outlined,
                        alPresionar: () => context.go(RutasApp.panelEmpresa),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: ColoresBusveeret.superficieClara,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: ColoresBusveeret.bordeClaro),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Plan mensual flota Busveeret',
                              style: tema.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ValidadoresFormulario.formatearCop(
                                _tarifaMensualCop,
                              ),
                              style: TipografiaBusveeret.credencialTabular(
                                color: ColoresBusveeret.tinta,
                                tamano: 28,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Incluye panel de flota, código único para conductores y telemetría GTFS-RT. Pago seguro procesado por Wompi Colombia.',
                              style: tema.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_checkoutActivo == null) ...[
                        BotonAccionBusveeret(
                          etiqueta: 'Pagar con Wompi',
                          icono: Icons.payments_outlined,
                          cargando: _procesandoPago,
                          alPresionar: _iniciarCheckout,
                        ),
                      ] else ...[
                        _ResumenCheckoutWompi(checkout: _checkoutActivo!),
                        const SizedBox(height: 14),
                        if (ConfiguracionEntorno.usarModoSimulado) ...[
                          BotonAccionBusveeret(
                            etiqueta: 'Confirmar pago aprobado (Sandbox)',
                            icono: Icons.verified_outlined,
                            cargando: _procesandoPago,
                            alPresionar: _simularAprobacionWompi,
                          ),
                          const SizedBox(height: 10),
                        ],
                        BotonAccionBusveeret(
                          etiqueta: 'Verificar estado de pago',
                          variante: VarianteBotonBusveeret.secundario,
                          cargando: _procesandoPago,
                          alPresionar: _cargarEstadoEmpresa,
                        ),
                      ],
                    ],
                    if (suscripciones.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 16),
                      Text(
                        'Historial de transacciones Wompi',
                        style: tema.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < suscripciones.length; i++) ...[
                        _FilaSuscripcion(suscripcion: suscripciones[i]),
                        if (i < suscripciones.length - 1) const Divider(),
                      ],
                    ],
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
}

class _ResumenCheckoutWompi extends StatelessWidget {
  const _ResumenCheckoutWompi({required this.checkout});

  final CheckoutWompi checkout;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ColoresBusveeret.rutaCianFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ColoresBusveeret.rutaCian.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Checkout Wompi generado', style: tema.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            'Referencia: ${checkout.referenciaPago}',
            style: TipografiaBusveeret.credencialTabular(
              color: ColoresBusveeret.tinta,
              tamano: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Monto: ${ValidadoresFormulario.formatearCop(checkout.montoCop)}',
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'URL de pasarela: ${checkout.urlCheckout}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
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
    final aprobada = suscripcion.estado == 'aprobada';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  suscripcion.referenciaPago,
                  style: TipografiaBusveeret.credencialTabular(
                    color: ColoresBusveeret.tinta,
                    tamano: 15,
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
          InsigniaEstado(
            texto: aprobada ? 'Aprobada' : 'Pendiente',
            tono: aprobada
                ? TonoInsigniaEstado.activo
                : TonoInsigniaEstado.pendiente,
          ),
        ],
      ),
    );
  }
}
