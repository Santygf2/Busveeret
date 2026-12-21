import '../../autenticacion/modelos/modelos_autenticacion.dart';

/// Datos firmados devueltos por `/empresas/suscripcion/checkout` para Wompi COP.
class CheckoutWompi {
  const CheckoutWompi({
    required this.suscripcionId,
    required this.referenciaPago,
    required this.montoCop,
    required this.montoCentavos,
    required this.moneda,
    required this.llavePublica,
    required this.firmaIntegridad,
    required this.urlCheckout,
    required this.urlRedireccion,
    required this.estado,
  });

  final String suscripcionId;
  final String referenciaPago;
  final int montoCop;
  final int montoCentavos;
  final String moneda;
  final String llavePublica;
  final String firmaIntegridad;
  final String urlCheckout;
  final String urlRedireccion;
  final String estado;

  factory CheckoutWompi.desdeJson(Map<String, dynamic> json) {
    return CheckoutWompi(
      suscripcionId: json['suscripcion_id']?.toString() ?? '',
      referenciaPago: json['referencia_pago']?.toString() ?? '',
      montoCop: (json['monto_cop'] as num?)?.toInt() ?? 150000,
      montoCentavos: (json['monto_centavos'] as num?)?.toInt() ?? 15000000,
      moneda: json['moneda']?.toString() ?? 'COP',
      llavePublica: json['llave_publica']?.toString() ?? '',
      firmaIntegridad: json['firma_integridad']?.toString() ?? '',
      urlCheckout: json['url_checkout']?.toString() ?? '',
      urlRedireccion: json['url_redireccion']?.toString() ?? '',
      estado: json['estado']?.toString() ?? 'pendiente',
    );
  }
}

/// Resumen de un intento o suscripción Wompi asociada a una empresa.
class SuscripcionResumen {
  const SuscripcionResumen({
    required this.id,
    required this.referenciaPago,
    this.transaccionWompiId,
    required this.montoCop,
    required this.estado,
    this.vigenteHasta,
    required this.creadaEn,
  });

  final String id;
  final String referenciaPago;
  final String? transaccionWompiId;
  final int montoCop;
  final String estado;
  final DateTime? vigenteHasta;
  final DateTime creadaEn;

  factory SuscripcionResumen.desdeJson(Map<String, dynamic> json) {
    final fechaVigencia = json['vigente_hasta']?.toString();
    final fechaCreacion = json['creada_en']?.toString();
    return SuscripcionResumen(
      id: json['id']?.toString() ?? '',
      referenciaPago: json['referencia_pago']?.toString() ?? '',
      transaccionWompiId: json['transaccion_wompi_id']?.toString(),
      montoCop: (json['monto_cop'] as num?)?.toInt() ?? 0,
      estado: json['estado']?.toString() ?? 'pendiente',
      vigenteHasta:
          fechaVigencia == null ? null : DateTime.tryParse(fechaVigencia),
      creadaEn: fechaCreacion == null
          ? DateTime.now()
          : (DateTime.tryParse(fechaCreacion) ?? DateTime.now()),
    );
  }
}

/// Detalle operativo de la empresa autenticada y su historial de pagos Wompi.
class EstadoEmpresaDetalle {
  const EstadoEmpresaDetalle({
    required this.empresa,
    required this.suscripciones,
  });

  final EmpresaResumen empresa;
  final List<SuscripcionResumen> suscripciones;

  factory EstadoEmpresaDetalle.desdeJson(Map<String, dynamic> json) {
    final lista = (json['suscripciones'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SuscripcionResumen.desdeJson)
        .toList();
    return EstadoEmpresaDetalle(
      empresa: EmpresaResumen.desdeJson(
        (json['empresa'] as Map<String, dynamic>?) ?? const {},
      ),
      suscripciones: lista,
    );
  }
}
