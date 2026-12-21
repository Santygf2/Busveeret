import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tipografia_busveeret.dart';
import 'movimiento_empresa.dart';

/// Código único de la empresa presentado como un letrero de ruta de bus.
///
/// Apagado mientras la suscripción está pendiente; al activarse se enciende
/// con un único movimiento (el momento de la pantalla de pago).
class LetreroCodigoEmpresa extends StatelessWidget {
  const LetreroCodigoEmpresa({
    super.key,
    required this.codigo,
    required this.encendido,
    required this.alCopiar,
  });

  final String codigo;
  final bool encendido;
  final VoidCallback alCopiar;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(encendido),
      tween: Tween(begin: encendido ? 0 : 1, end: 1),
      duration: MovimientoEmpresa.duracion(context, MovimientoEmpresa.momento),
      curve: MovimientoEmpresa.salida,
      builder: (context, avance, _) => Transform.scale(
        scale: encendido ? 0.95 + 0.05 * avance : 1,
        child: _construirLetrero(context, encendido ? avance : 0),
      ),
    );
  }

  Widget _construirLetrero(BuildContext context, double brillo) {
    final tema = Theme.of(context);
    final acento = encendido
        ? ColoresBusveeret.rutaCian
        : ColoresBusveeret.turnoAmbar;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: ColoresBusveeret.superficieCabina,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: encendido
              ? ColoresBusveeret.rutaCian.withValues(alpha: 0.25 + 0.3 * brillo)
              : tema.colorScheme.outline,
        ),
        boxShadow: [
          if (encendido)
            BoxShadow(
              color: ColoresBusveeret.rutaCian.withValues(alpha: 0.22 * brillo),
              blurRadius: 28,
              spreadRadius: -6,
            ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: acento),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Código de empresa',
                            style: tema.textTheme.labelMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copiar código',
                          visualDensity: VisualDensity.compact,
                          onPressed: alCopiar,
                          icon: const Icon(Icons.copy_rounded, size: 19),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        codigo,
                        style: TipografiaBusveeret.cifraDestacada(
                          color: encendido
                              ? ColoresBusveeret.tintaClara
                              : ColoresBusveeret.tintaClaraSecundaria,
                          tamano: 44,
                        ).copyWith(letterSpacing: 2.5),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      encendido
                          ? 'Tus conductores entran con su cédula y este código.'
                          : 'Tus conductores podrán usarlo cuando se apruebe el pago.',
                      style: tema.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
