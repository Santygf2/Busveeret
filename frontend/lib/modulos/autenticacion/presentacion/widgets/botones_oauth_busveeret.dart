import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../modelos/modelos_autenticacion.dart';

/// Bloque compacto de acceso con proveedores OAuth (Google y Apple).
class BotonesOAuthBusveeret extends StatelessWidget {
  const BotonesOAuthBusveeret({
    super.key,
    required this.alSeleccionarProveedor,
    this.cargando = false,
  });

  final ValueChanged<ProveedorOAuth> alSeleccionarProveedor;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'o continúa con',
                style: tema.textTheme.bodyMedium,
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: BotonAccionBusveeret(
                etiqueta: 'Google',
                icono: Icons.g_mobiledata_rounded,
                variante: VarianteBotonBusveeret.secundario,
                alPresionar: cargando
                    ? null
                    : () => alSeleccionarProveedor(ProveedorOAuth.google),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: BotonAccionBusveeret(
                etiqueta: 'Apple',
                icono: Icons.apple,
                variante: VarianteBotonBusveeret.secundario,
                alPresionar: cargando
                    ? null
                    : () => alSeleccionarProveedor(ProveedorOAuth.apple),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
