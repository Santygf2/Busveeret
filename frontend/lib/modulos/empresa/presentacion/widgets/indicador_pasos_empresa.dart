import 'package:material_ui/material_ui.dart';

import 'movimiento_empresa.dart';

/// Indicador de avance del registro: una barra por paso con su nombre.
class IndicadorPasosEmpresa extends StatelessWidget {
  const IndicadorPasosEmpresa({
    super.key,
    required this.pasos,
    required this.pasoActual,
  });

  final List<String> pasos;
  final int pasoActual;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final duracion = MovimientoEmpresa.duracion(
      context,
      MovimientoEmpresa.paso,
    );

    return Semantics(
      label: 'Paso ${pasoActual + 1} de ${pasos.length}: ${pasos[pasoActual]}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 0; i < pasos.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedContainer(
                      duration: duracion,
                      curve: MovimientoEmpresa.salida,
                      height: 4,
                      decoration: BoxDecoration(
                        color: i <= pasoActual
                            ? tema.colorScheme.primary
                            : tema.colorScheme.outline,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (i < pasoActual) ...[
                          Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: tema.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            pasos[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.labelMedium?.copyWith(
                              color: i == pasoActual
                                  ? tema.colorScheme.onSurface
                                  : null,
                              fontWeight: i == pasoActual
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
