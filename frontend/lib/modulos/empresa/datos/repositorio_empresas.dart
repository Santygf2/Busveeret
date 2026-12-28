import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/proveedores_nucleo.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../../autenticacion/modelos/modelos_autenticacion.dart';
import '../modelos/modelos_wompi.dart';

/// Puerto de datos para gestión de suscripción empresarial y pasarela Wompi.
abstract class RepositorioEmpresas {
  Future<EstadoEmpresaDetalle> obtenerMiEmpresa({
    EmpresaResumen? empresaFallback,
  });

  Future<CheckoutWompi> iniciarCheckoutWompi({
    required EmpresaResumen empresa,
    int? montoCop,
  });

  /// Solo disponible en entorno simulado local para validar activación de webhook.
  Future<EstadoEmpresaDetalle> simularConfirmacionWompi({
    required String referenciaPago,
  });

  /// Solo disponible en entorno simulado local para validar un pago rechazado.
  Future<EstadoEmpresaDetalle> simularRechazoWompi({
    required String referenciaPago,
  });
}

/// Adaptador HTTP conectado a `/empresas/mi-empresa` y `/empresas/suscripcion/checkout`.
class RepositorioEmpresasHttp implements RepositorioEmpresas {
  RepositorioEmpresasHttp({required this.clienteApi});

  final ClienteApi clienteApi;

  @override
  Future<EstadoEmpresaDetalle> obtenerMiEmpresa({
    EmpresaResumen? empresaFallback,
  }) async {
    final respuesta = await clienteApi.obtener('/empresas/mi-empresa');
    return EstadoEmpresaDetalle.desdeJson(respuesta);
  }

  @override
  Future<CheckoutWompi> iniciarCheckoutWompi({
    required EmpresaResumen empresa,
    int? montoCop,
  }) async {
    final respuesta = await clienteApi.enviarPost(
      '/empresas/suscripcion/checkout',
      cuerpo: montoCop == null
          ? const <String, dynamic>{}
          : {'monto_cop': montoCop},
    );
    return CheckoutWompi.desdeJson(respuesta);
  }

  @override
  Future<EstadoEmpresaDetalle> simularConfirmacionWompi({
    required String referenciaPago,
  }) {
    return obtenerMiEmpresa();
  }

  @override
  Future<EstadoEmpresaDetalle> simularRechazoWompi({
    required String referenciaPago,
  }) {
    return obtenerMiEmpresa();
  }
}

/// Adaptador simulado en memoria para pruebas locales del checkout Wompi COP.
class RepositorioEmpresasSimulado implements RepositorioEmpresas {
  RepositorioEmpresasSimulado({
    this.retardoSimulado = const Duration(milliseconds: 180),
  });

  final Duration retardoSimulado;
  EmpresaResumen? _empresaActual;
  final List<SuscripcionResumen> _suscripciones = [];
  int _secuencia = 1;

  Future<void> _esperar() async {
    if (retardoSimulado > Duration.zero) {
      await Future<void>.delayed(retardoSimulado);
    }
  }

  EmpresaResumen _asegurarEmpresa(EmpresaResumen? fallback) {
    if (_empresaActual != null) return _empresaActual!;
    _empresaActual =
        fallback ??
        const EmpresaResumen(
          id: 'emp-002',
          razonSocial: 'Expreso Sabana Ltda.',
          nit: '901987654-3',
          codigoEmpresa: 'BUS-PAGO01',
          correo: 'operaciones@expresosabana.co',
          telefono: '+573104445566',
          direccion: 'Carrera 15 # 45-12, Bogotá',
          estadoSuscripcion: EstadoSuscripcionEmpresa.pendientePago,
        );
    return _empresaActual!;
  }

  @override
  Future<EstadoEmpresaDetalle> obtenerMiEmpresa({
    EmpresaResumen? empresaFallback,
  }) async {
    await _esperar();
    final empresa = _asegurarEmpresa(empresaFallback);
    return EstadoEmpresaDetalle(
      empresa: empresa,
      suscripciones: List.unmodifiable(_suscripciones),
    );
  }

  @override
  Future<CheckoutWompi> iniciarCheckoutWompi({
    required EmpresaResumen empresa,
    int? montoCop,
  }) async {
    await _esperar();
    _empresaActual = empresa;
    final monto = montoCop ?? 150000;
    final referencia = 'BVR-WOMPI-${empresa.codigoEmpresa}-${_secuencia++}';
    final suscripcionId = 'sus-$_secuencia';

    _suscripciones.insert(
      0,
      SuscripcionResumen(
        id: suscripcionId,
        referenciaPago: referencia,
        montoCop: monto,
        estado: 'pendiente',
        creadaEn: DateTime.now(),
      ),
    );

    return CheckoutWompi(
      suscripcionId: suscripcionId,
      referenciaPago: referencia,
      montoCop: monto,
      montoCentavos: monto * 100,
      moneda: 'COP',
      llavePublica: 'pub_test_busveeret_colombia',
      firmaIntegridad: 'sha256-simulada-$referencia',
      urlCheckout: 'https://checkout.wompi.co/p/?reference=$referencia',
      urlRedireccion: 'busveeret://empresa/pago-confirmado',
      estado: 'pendiente',
    );
  }

  @override
  Future<EstadoEmpresaDetalle> simularConfirmacionWompi({
    required String referenciaPago,
  }) async {
    await _esperar();
    final actual = _asegurarEmpresa(null);
    // Igual que el backend: renovar suma los días al final de la vigencia.
    final ahora = DateTime.now();
    final previa = actual.suscripcionVigenteHasta;
    final inicio = previa != null && previa.isAfter(ahora) ? previa : ahora;
    final vigencia = inicio.add(const Duration(days: 30));

    _empresaActual = EmpresaResumen(
      id: actual.id,
      razonSocial: actual.razonSocial,
      nit: actual.nit,
      codigoEmpresa: actual.codigoEmpresa,
      correo: actual.correo,
      telefono: actual.telefono,
      direccion: actual.direccion,
      estadoSuscripcion: EstadoSuscripcionEmpresa.activa,
      suscripcionVigenteHasta: vigencia,
    );

    for (var i = 0; i < _suscripciones.length; i++) {
      if (_suscripciones[i].referenciaPago == referenciaPago) {
        final previa = _suscripciones[i];
        _suscripciones[i] = SuscripcionResumen(
          id: previa.id,
          referenciaPago: previa.referenciaPago,
          transaccionWompiId: 'wmp-tx-${i + 1001}',
          montoCop: previa.montoCop,
          estado: 'aprobada',
          vigenteHasta: vigencia,
          creadaEn: previa.creadaEn,
        );
      }
    }

    return EstadoEmpresaDetalle(
      empresa: _empresaActual!,
      suscripciones: List.unmodifiable(_suscripciones),
    );
  }

  @override
  Future<EstadoEmpresaDetalle> simularRechazoWompi({
    required String referenciaPago,
  }) async {
    await _esperar();
    final actual = _asegurarEmpresa(null);

    for (var i = 0; i < _suscripciones.length; i++) {
      if (_suscripciones[i].referenciaPago == referenciaPago) {
        final previa = _suscripciones[i];
        _suscripciones[i] = SuscripcionResumen(
          id: previa.id,
          referenciaPago: previa.referenciaPago,
          transaccionWompiId: 'wmp-tx-${i + 2001}',
          montoCop: previa.montoCop,
          estado: 'rechazada',
          creadaEn: previa.creadaEn,
        );
      }
    }

    return EstadoEmpresaDetalle(
      empresa: actual,
      suscripciones: List.unmodifiable(_suscripciones),
    );
  }
}

/// Proveedor del repositorio de empresas y Wompi.
final proveedorRepositorioEmpresas = Provider<RepositorioEmpresas>((ref) {
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioEmpresasSimulado();
  }
  return RepositorioEmpresasHttp(clienteApi: ref.watch(proveedorClienteApi));
});
