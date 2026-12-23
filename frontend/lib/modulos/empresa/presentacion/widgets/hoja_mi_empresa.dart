import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../autenticacion/modelos/modelos_autenticacion.dart';
import '../../dominio/pendientes_empresa.dart';
import '../../dominio/vigencia_suscripcion.dart';
import 'letrero_codigo_empresa.dart';
import 'movimiento_empresa.dart';

/// Mensaje listo para enviar a un conductor por WhatsApp o SMS.
String invitacionConductor(EmpresaResumen empresa) =>
    'Hola. ${empresa.razonSocial} te registró como conductor en BusVeeret.\n'
    '1. Abre la app, toca "Usuario" y elige "Conductor bus".\n'
    '2. Escribe tu número de cédula.\n'
    '3. Escribe el código de la empresa: ${empresa.codigoEmpresa}';

/// Hoja con el código, la invitación, la suscripción y los datos de la empresa.
class HojaMiEmpresa extends StatefulWidget {
  const HojaMiEmpresa({
    super.key,
    required this.empresa,
    required this.ahora,
    required this.alVerSuscripcion,
  });

  final EmpresaResumen empresa;
  final DateTime ahora;
  final VoidCallback alVerSuscripcion;

  static Future<void> mostrar(
    BuildContext context, {
    required EmpresaResumen empresa,
    required VoidCallback alVerSuscripcion,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (hoja) => HojaMiEmpresa(
        empresa: empresa,
        ahora: DateTime.now(),
        alVerSuscripcion: () {
          Navigator.of(hoja).pop();
          alVerSuscripcion();
        },
      ),
    );
  }

  @override
  State<HojaMiEmpresa> createState() => _HojaMiEmpresaState();
}

class _HojaMiEmpresaState extends State<HojaMiEmpresa> {
  String? _copiado;

  void _copiar(String texto, String aviso) {
    Clipboard.setData(ClipboardData(text: texto));
    setState(() => _copiado = aviso);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final empresa = widget.empresa;
    final operativa = empresa.operativa(widget.ahora);
    final dias = empresa.diasRestantes(widget.ahora);
    final vence = empresa.suscripcionVigenteHasta;
    final porVencer =
        empresa.vencida(widget.ahora) ||
        (dias != null && dias <= PendientesEmpresa.diasAvisoVencimiento);
    final invitacion = invitacionConductor(empresa);

    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(empresa.razonSocial, style: tema.textTheme.titleLarge),
              const SizedBox(height: 14),
              LetreroCodigoEmpresa(
                codigo: empresa.codigoEmpresa,
                encendido: operativa,
                alCopiar: () =>
                    _copiar(empresa.codigoEmpresa, 'Código copiado.'),
              ),
              const SizedBox(height: 18),
              Text(
                'Invitación para tus conductores',
                style: tema.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(invitacion, style: tema.textTheme.bodyMedium),
              const SizedBox(height: 12),
              PresionableEmpresa(
                child: BotonAccionBusveeret(
                  etiqueta: 'Copiar invitación',
                  icono: Icons.content_copy_rounded,
                  alPresionar: () => _copiar(
                    invitacion,
                    'Invitación copiada. Pégala en WhatsApp.',
                  ),
                ),
              ),
              if (_copiado != null) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _copiado!,
                    textAlign: TextAlign.center,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF4ADE80),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Text('Suscripción', style: tema.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                switch ((empresa.vencida(widget.ahora), operativa, vence)) {
                  (true, _, _) => 'Venció. Tus conductores no pueden entrar hasta que renueves.',
                  (_, true, final DateTime f) =>
                    'Activa hasta el ${FechasEmpresa.larga(f)}. '
                        'Vence ${FechasEmpresa.enCuantosDias(dias!)}.',
                  _ => '${empresa.estadoSuscripcion.etiquetaVisible}.',
                },
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: porVencer ? ColoresBusveeret.turnoAmbar : null,
                ),
              ),
              const SizedBox(height: 10),
              BotonAccionBusveeret(
                etiqueta: porVencer ? 'Renovar suscripción' : 'Ver pagos',
                variante: VarianteBotonBusveeret.secundario,
                icono: Icons.receipt_long_outlined,
                alPresionar: widget.alVerSuscripcion,
              ),
              const SizedBox(height: 22),
              Text('Datos registrados', style: tema.textTheme.titleMedium),
              const SizedBox(height: 4),
              for (final (nombre, valor) in [
                ('NIT', empresa.nit),
                ('Correo', empresa.correo),
                ('Teléfono', empresa.telefono),
                ('Dirección', empresa.direccion),
              ])
                if (valor.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombre,
                          style: tema.textTheme.labelMedium?.copyWith(
                            color: tema.textTheme.bodyMedium?.color,
                          ),
                        ),
                        Text(valor, style: tema.textTheme.bodyLarge),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
