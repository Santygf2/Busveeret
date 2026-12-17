import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';

/// Campo de código OTP de 6 dígitos con acción directa para solicitar envío al correo.
class CampoOtpConEnvio extends StatelessWidget {
  const CampoOtpConEnvio({
    super.key,
    required this.controlador,
    required this.alSolicitarOtp,
    this.etiqueta = 'Código OTP',
    this.enviandoOtp = false,
    this.mensajeConfirmacion,
    this.habilitado = true,
  });

  final TextEditingController controlador;
  final VoidCallback alSolicitarOtp;
  final String etiqueta;
  final bool enviandoOtp;
  final String? mensajeConfirmacion;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: CampoEntradaBusveeret(
                etiqueta: etiqueta,
                controlador: controlador,
                textoSugerencia: '123456',
                tipoTeclado: TextInputType.number,
                accionTeclado: TextInputAction.done,
                usarCifrasTabulares: true,
                maximoCaracteres: 6,
                habilitado: habilitado,
                formateadores: [FilteringTextInputFormatter.digitsOnly],
                validador: ValidadoresFormulario.validarCodigoOtp,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 54,
              child: OutlinedButton(
                onPressed: habilitado && !enviandoOtp ? alSolicitarOtp : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: tema.colorScheme.primary,
                  side: BorderSide(color: tema.colorScheme.outline, width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: enviandoOtp
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: tema.colorScheme.primary,
                        ),
                      )
                    : Text(
                        'Enviar código',
                        style: tema.textTheme.labelMedium?.copyWith(
                          color: tema.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
        if (mensajeConfirmacion != null) ...[
          const SizedBox(height: 6),
          Text(
            mensajeConfirmacion!,
            style: tema.textTheme.bodyMedium?.copyWith(
              color: ColoresBusveeret.operacionVerde,
              fontSize: 13,
            ),
          ),
        ],
      ],
    );
  }
}
