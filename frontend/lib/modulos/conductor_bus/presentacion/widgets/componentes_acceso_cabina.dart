import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Piezas visuales de la pantalla de acceso a cabina del Conductor de Bus.

/// Píldora translúcida de la barra superior (botón "Volver" y etiqueta de rol).
class PildoraCabinaDiscreta extends StatelessWidget {
  const PildoraCabinaDiscreta({
    super.key,
    required this.child,
    this.alPresionar,
  });

  final Widget child;
  final VoidCallback? alPresionar;

  @override
  Widget build(BuildContext context) {
    final contenido = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0xFF071326).withValues(alpha: 0.52),
        border: Border.all(
          color: const Color(0xFF93C5FD).withValues(alpha: 0.24),
        ),
      ),
      child: child,
    );

    if (alPresionar == null) return contenido;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: alPresionar,
        borderRadius: BorderRadius.circular(20),
        child: contenido,
      ),
    );
  }
}

/// Campo de texto translúcido con etiqueta superior para el formulario de cabina.
class CampoCabinaMinimalista extends StatelessWidget {
  const CampoCabinaMinimalista({
    super.key,
    required this.etiqueta,
    required this.sugerencia,
    required this.controlador,
    required this.validador,
    this.tipoTeclado = TextInputType.text,
    this.accionTeclado = TextInputAction.next,
    this.habilitado = true,
    this.alEnviar,
  });

  final String etiqueta;
  final String sugerencia;
  final TextEditingController controlador;
  final String? Function(String?) validador;
  final TextInputType tipoTeclado;
  final TextInputAction accionTeclado;
  final bool habilitado;
  final ValueChanged<String>? alEnviar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          etiqueta,
          style: GoogleFonts.barlow(
            color: const Color(0xFFCBD5E1),
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controlador,
          enabled: habilitado,
          keyboardType: tipoTeclado,
          textInputAction: accionTeclado,
          validator: validador,
          onFieldSubmitted: alEnviar,
          style: GoogleFonts.barlow(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: sugerencia,
            hintStyle: GoogleFonts.barlow(
              color: const Color(0xFF94A3B8).withValues(alpha: 0.72),
              fontSize: 14.5,
            ),
            isDense: true,
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.06),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: const Color(0xFF93C5FD).withValues(alpha: 0.20),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: const Color(0xFF93C5FD).withValues(alpha: 0.22),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFF38BDF8),
                width: 1.3,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFF87171)),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: Color(0xFFF87171),
                width: 1.3,
              ),
            ),
            errorMaxLines: 2,
            errorStyle: GoogleFonts.barlow(
              color: const Color(0xFFFCA5A5),
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

/// Botón principal azul con leve escala al presionar y estado de carga.
class BotonCabinaBus extends StatefulWidget {
  const BotonCabinaBus({
    super.key,
    required this.etiqueta,
    required this.cargando,
    required this.alPresionar,
  });

  final String etiqueta;
  final bool cargando;
  final VoidCallback alPresionar;

  @override
  State<BotonCabinaBus> createState() => EstadoBotonCabinaBus();
}

class EstadoBotonCabinaBus extends State<BotonCabinaBus> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(28);
    return AnimatedScale(
      scale: _presionado ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          borderRadius: radio,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2484FF), Color(0xFF0B52DE)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1D6FFF).withValues(alpha: 0.28),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radio,
            onHighlightChanged: (activo) {
              if (_presionado != activo) {
                setState(() => _presionado = activo);
              }
            },
            onTap: widget.cargando
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    widget.alPresionar();
                  },
            child: Center(
              child: widget.cargando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.etiqueta,
                          style: GoogleFonts.barlow(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 18,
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

/// Título y subtítulo de la tarjeta de acceso a cabina.
class EncabezadoAccesoCabina extends StatelessWidget {
  const EncabezadoAccesoCabina({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Acceso a cabina',
          style: GoogleFonts.barlow(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w600,
            height: 1.15,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ingresa con tu cédula y el código único de tu empresa.',
          style: GoogleFonts.barlow(
            color: const Color(0xFFCBD5E1).withValues(alpha: 0.85),
            fontSize: 13,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

/// Recuadro rojo translúcido con el error devuelto al intentar ingresar.
class AvisoErrorAccesoCabina extends StatelessWidget {
  const AvisoErrorAccesoCabina({super.key, required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFFEF4444).withValues(alpha: 0.16),
        border: Border.all(
          color: const Color(0xFFFCA5A5).withValues(alpha: 0.45),
        ),
      ),
      child: Text(
        mensaje,
        style: GoogleFonts.barlow(
          color: const Color(0xFFFEE2E2),
          fontSize: 12.5,
          height: 1.35,
        ),
      ),
    );
  }
}

/// Texto "¿Usas otro perfil? Otros accesos" para volver al acceso general.
class EnlaceOtrosAccesos extends StatelessWidget {
  const EnlaceOtrosAccesos({super.key, required this.alPresionar});

  /// `null` deshabilita el enlace (por ejemplo, mientras se ingresa).
  final VoidCallback? alPresionar;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '¿Usas otro perfil? ',
          style: GoogleFonts.barlow(
            color: const Color(0xFFCBD5E1).withValues(alpha: 0.85),
            fontSize: 13,
          ),
        ),
        GestureDetector(
          onTap: alPresionar,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Text(
              'Otros accesos',
              style: GoogleFonts.barlow(
                color: const Color(0xFF60A5FA),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
