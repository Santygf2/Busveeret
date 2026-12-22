import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _PublicacionSocialDemo {
  const _PublicacionSocialDemo({
    required this.id,
    required this.autor,
    required this.ciudad,
    required this.descripcion,
    required this.etiquetaRuta,
    required this.meGustaIniciales,
    required this.comentarios,
    required this.iconoEscena,
    required this.gradiente,
  });

  final String id;
  final String autor;
  final String ciudad;
  final String descripcion;
  final String etiquetaRuta;
  final int meGustaIniciales;
  final int comentarios;
  final IconData iconoEscena;
  final List<Color> gradiente;
}

/// Apartado **Social** del Pasajero: feed vertical estilo videos cortos (reels)
/// enfocado en movilidad, rutas recomendadas y comunidad BusVeeret, con estética
/// futurista limpia y sin saturación visual.
class PantallaSocialPasajero extends StatefulWidget {
  const PantallaSocialPasajero({super.key});

  @override
  State<PantallaSocialPasajero> createState() => _PantallaSocialPasajeroState();
}

class _PantallaSocialPasajeroState extends State<PantallaSocialPasajero> {
  static const List<_PublicacionSocialDemo> _publicaciones = [
    _PublicacionSocialDemo(
      id: 'reel-01',
      autor: '@busveeret_cali',
      ciudad: 'Cali · Corredor Sur',
      descripcion:
          'Así se ve la nueva ruta rápida hacia el sur con aviso de voz 3 minutos antes de llegar a tu parada.',
      etiquetaRuta: 'Ruta T31 · En vivo',
      meGustaIniciales: 342,
      comentarios: 28,
      iconoEscena: Icons.directions_bus_rounded,
      gradiente: [Color(0xFF0A2444), Color(0xFF051124), Color(0xFF040B16)],
    ),
    _PublicacionSocialDemo(
      id: 'reel-02',
      autor: '@viajes_petfriendly',
      ciudad: 'Bogotá · Chapinero',
      descripcion:
          'Viajando con Toby en particular verificado. Con su carnet cargado en BusVeeret el conductor aprobó el cupo en segundos.',
      etiquetaRuta: 'Particular · Con mascota',
      meGustaIniciales: 518,
      comentarios: 41,
      iconoEscena: Icons.pets_rounded,
      gradiente: [Color(0xFF0D2842), Color(0xFF071528), Color(0xFF040B16)],
    ),
    _PublicacionSocialDemo(
      id: 'reel-03',
      autor: '@comunidad_rutas',
      ciudad: 'Medellín · Av. El Poblado',
      descripcion:
          'Tip nocturno: revisa las alertas en vía antes de salir para evitar trancones y elegir el desvío más rápido.',
      etiquetaRuta: 'Comunidad · Alerta vial',
      meGustaIniciales: 289,
      comentarios: 19,
      iconoEscena: Icons.radar_rounded,
      gradiente: [Color(0xFF0B1F3A), Color(0xFF061325), Color(0xFF040B16)],
    ),
  ];

  final Set<String> _meGustaActivos = {};
  int _filtroSuperior = 0; // 0: Para ti, 1: Rutas

  void _alternarMeGusta(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_meGustaActivos.contains(id)) {
        _meGustaActivos.remove(id);
      } else {
        _meGustaActivos.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            scrollDirection: Axis.vertical,
            itemCount: _publicaciones.length,
            itemBuilder: (context, indice) {
              final item = _publicaciones[indice];
              final tieneMeGusta = _meGustaActivos.contains(item.id);
              final totalMeGusta =
                  item.meGustaIniciales + (tieneMeGusta ? 1 : 0);

              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: item.gradiente,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Escena visual limpia al centro (lista para video reel real)
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF38BDF8)
                                  .withValues(alpha: 0.10),
                              border: Border.all(
                                color: const Color(0xFF7DD3FC)
                                    .withValues(alpha: 0.28),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF38BDF8)
                                      .withValues(alpha: 0.16),
                                  blurRadius: 36,
                                ),
                              ],
                            ),
                            child: Icon(
                              item.iconoEscena,
                              color: const Color(0xFFBAE6FD),
                              size: 46,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Desliza para ver más videos',
                            style: GoogleFonts.barlow(
                              color: const Color(0xFF94A3B8)
                                  .withValues(alpha: 0.78),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Degradado inferior para legibilidad sin saturar
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.55, 1.0],
                            colors: [
                              Colors.black.withValues(alpha: 0.28),
                              Colors.transparent,
                              const Color(0xFF040B16).withValues(alpha: 0.90),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Contenido inferior + barra vertical de acciones a la derecha
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 66, 16, 20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0C1E38)
                                          .withValues(alpha: 0.80),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(0xFF38BDF8)
                                            .withValues(alpha: 0.32),
                                      ),
                                    ),
                                    child: Text(
                                      item.etiquetaRuta,
                                      style: GoogleFonts.barlow(
                                        color: const Color(0xFF7DD3FC),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    item.autor,
                                    style: GoogleFonts.barlow(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.ciudad,
                                    style: GoogleFonts.barlow(
                                      color: const Color(0xFF94A3B8),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.descripcion,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.barlow(
                                      color: const Color(0xFFE2E8F0),
                                      fontSize: 14,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                _AccionLateralReel(
                                  icono: tieneMeGusta
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  colorIcono: tieneMeGusta
                                      ? const Color(0xFF38BDF8)
                                      : Colors.white,
                                  etiqueta: '$totalMeGusta',
                                  alPresionar: () => _alternarMeGusta(item.id),
                                ),
                                const SizedBox(height: 16),
                                _AccionLateralReel(
                                  icono: Icons.chat_bubble_outline_rounded,
                                  colorIcono: Colors.white,
                                  etiqueta: '${item.comentarios}',
                                  alPresionar: () {
                                    HapticFeedback.selectionClick();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Los comentarios de la comunidad se habilitarán pronto.',
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                _AccionLateralReel(
                                  icono: Icons.share_outlined,
                                  colorIcono: Colors.white,
                                  etiqueta: 'Enviar',
                                  alPresionar: () {
                                    HapticFeedback.selectionClick();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Enlace de publicación listo para compartir.',
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Selector superior flotante discreto: Para ti | Rutas
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF071326).withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF7DD3FC).withValues(alpha: 0.20),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PestanaSuperiorSocial(
                        texto: 'Para ti',
                        activo: _filtroSuperior == 0,
                        alPresionar: () => setState(() => _filtroSuperior = 0),
                      ),
                      _PestanaSuperiorSocial(
                        texto: 'Rutas',
                        activo: _filtroSuperior == 1,
                        alPresionar: () => setState(() => _filtroSuperior = 1),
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

class _PestanaSuperiorSocial extends StatelessWidget {
  const _PestanaSuperiorSocial({
    required this.texto,
    required this.activo,
    required this.alPresionar,
  });

  final String texto;
  final bool activo;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: alPresionar,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: activo
              ? const Color(0xFF1D7AFC).withValues(alpha: 0.34)
              : Colors.transparent,
        ),
        child: Text(
          texto,
          style: GoogleFonts.barlow(
            color: activo ? Colors.white : const Color(0xFF94A3B8),
            fontSize: 13.5,
            fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _AccionLateralReel extends StatelessWidget {
  const _AccionLateralReel({
    required this.icono,
    required this.colorIcono,
    required this.etiqueta,
    required this.alPresionar,
  });

  final IconData icono;
  final Color colorIcono;
  final String etiqueta;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: alPresionar,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF0A172B).withValues(alpha: 0.72),
              border: Border.all(
                color: const Color(0xFF7DD3FC).withValues(alpha: 0.22),
              ),
            ),
            child: Icon(icono, color: colorIcono, size: 22),
          ),
          const SizedBox(height: 4),
          Text(
            etiqueta,
            style: GoogleFonts.barlow(
              color: const Color(0xFFE2E8F0),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
