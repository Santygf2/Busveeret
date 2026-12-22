import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';

/// Hub futurista de **Transporte** para el Pasajero.
///
/// Presenta de forma limpia y sin saturación visual las dos modalidades
/// principales (**Bus** y **Particular**) junto con accesos discretos al
/// **Asistente IA** y las **Alertas en ruta**.
class PantallaTransportePasajero extends StatelessWidget {
  const PantallaTransportePasajero({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fondo azul medianoche con atmósfera serena
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF071428),
                  Color(0xFF040B16),
                  Color(0xFF040B16),
                ],
              ),
            ),
          ),

          // Destello ambiental cian sutil en la esquina superior derecha
          Positioned(
            top: -80,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF38BDF8).withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Encabezado limpio
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Transporte',
                                  style: GoogleFonts.barlow(
                                    color: Colors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.4,
                                    height: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Elige cómo quieres moverte hoy.',
                                  style: GoogleFonts.barlow(
                                    color: const Color(0xFF94A3B8),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0E2340)
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFF38BDF8)
                                    .withValues(alpha: 0.30),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Color(0xFF34D399),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'En vivo',
                                  style: GoogleFonts.barlow(
                                    color: const Color(0xFFE0F2FE),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // Tarjeta principal 1: Bus
                      _TarjetaModalidadTransporte(
                        titulo: 'Bus',
                        subtitulo:
                            'Ubica buses en tiempo real, paradas y alertas de llegada.',
                        detalle: 'Mapa en vivo · Avisos por voz',
                        icono: Icons.directions_bus_rounded,
                        acentoPrimario: const Color(0xFF38BDF8),
                        acentoSecundario: const Color(0xFF0284C7),
                        alPresionar: () => context.push(RutasApp.pasajeroBuses),
                      ),

                      const SizedBox(height: 16),

                      // Tarjeta principal 2: Particular
                      _TarjetaModalidadTransporte(
                        titulo: 'Particular',
                        subtitulo:
                            'Viajes compartidos en curso o programados con cupo asegurado.',
                        detalle: 'Conductores verificados · Mascotas',
                        icono: Icons.directions_car_rounded,
                        acentoPrimario: const Color(0xFF60A5FA),
                        acentoSecundario: const Color(0xFF2563EB),
                        alPresionar: () =>
                            context.push(RutasApp.pasajeroParticular),
                      ),

                      const SizedBox(height: 26),

                      // Accesos rápidos secundarios discretos (sin saturar)
                      Text(
                        'Herramientas de viaje',
                        style: GoogleFonts.barlow(
                          color: const Color(0xFF94A3B8),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _AccesoSecundarioTransporte(
                              titulo: 'Asistente IA',
                              subtitulo: 'Rutas y paradas',
                              icono: Icons.auto_awesome_rounded,
                              colorAcento: const Color(0xFF38BDF8),
                              alPresionar: () =>
                                  context.push(RutasApp.chatIaTransporte),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AccesoSecundarioTransporte(
                              titulo: 'Alertas',
                              subtitulo: 'Reportes en vía',
                              icono: Icons.warning_amber_rounded,
                              colorAcento: const Color(0xFFFBBF24),
                              alPresionar: () =>
                                  context.push(RutasApp.pasajeroAlertas),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaModalidadTransporte extends StatefulWidget {
  const _TarjetaModalidadTransporte({
    required this.titulo,
    required this.subtitulo,
    required this.detalle,
    required this.icono,
    required this.acentoPrimario,
    required this.acentoSecundario,
    required this.alPresionar,
  });

  final String titulo;
  final String subtitulo;
  final String detalle;
  final IconData icono;
  final Color acentoPrimario;
  final Color acentoSecundario;
  final VoidCallback alPresionar;

  @override
  State<_TarjetaModalidadTransporte> createState() =>
      _TarjetaModalidadTransporteState();
}

class _TarjetaModalidadTransporteState
    extends State<_TarjetaModalidadTransporte> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(24);
    return AnimatedScale(
      scale: _presionado ? 0.98 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: radio,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF0C1D36).withValues(alpha: _presionado ? 0.96 : 0.88),
              const Color(0xFF071324).withValues(alpha: 0.94),
            ],
          ),
          border: Border.all(
            color: widget.acentoPrimario
                .withValues(alpha: _presionado ? 0.65 : 0.26),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: widget.acentoSecundario
                  .withValues(alpha: _presionado ? 0.22 : 0.10),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radio,
            splashColor: widget.acentoPrimario.withValues(alpha: 0.14),
            highlightColor: widget.acentoPrimario.withValues(alpha: 0.06),
            onHighlightChanged: (activo) {
              if (_presionado != activo) {
                setState(() => _presionado = activo);
              }
            },
            onTap: () {
              HapticFeedback.selectionClick();
              widget.alPresionar();
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  // Emblema luminoso de modalidad
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          widget.acentoPrimario.withValues(alpha: 0.26),
                          widget.acentoSecundario.withValues(alpha: 0.14),
                        ],
                      ),
                      border: Border.all(
                        color: widget.acentoPrimario.withValues(alpha: 0.42),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      widget.icono,
                      color: const Color(0xFFE0F2FE),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.titulo,
                          style: GoogleFonts.barlow(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          widget.subtitulo,
                          style: GoogleFonts.barlow(
                            color: const Color(0xFFCBD5E1),
                            fontSize: 13.5,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.detalle,
                          style: GoogleFonts.barlow(
                            color: widget.acentoPrimario,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: widget.acentoPrimario.withValues(alpha: 0.85),
                    size: 16,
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

class _AccesoSecundarioTransporte extends StatelessWidget {
  const _AccesoSecundarioTransporte({
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.colorAcento,
    required this.alPresionar,
  });

  final String titulo;
  final String subtitulo;
  final IconData icono;
  final Color colorAcento;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(18);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radio,
        color: const Color(0xFF0A172B).withValues(alpha: 0.85),
        border: Border.all(
          color: const Color(0xFF7DD3FC).withValues(alpha: 0.16),
          width: 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radio,
          onTap: () {
            HapticFeedback.selectionClick();
            alPresionar();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorAcento.withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    icono,
                    size: 19,
                    color: colorAcento,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.barlow(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        subtitulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.barlow(
                          color: const Color(0xFF94A3B8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
