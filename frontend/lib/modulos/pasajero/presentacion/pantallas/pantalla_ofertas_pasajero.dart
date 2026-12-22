import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _OfertaLaboralDemo {
  const _OfertaLaboralDemo({
    required this.id,
    required this.cargo,
    required this.empresa,
    required this.ciudad,
    required this.salario,
    required this.jornada,
    required this.categoria,
  });

  final String id;
  final String cargo;
  final String empresa;
  final String ciudad;
  final String salario;
  final String jornada;
  final String categoria;
}

/// Apartado **Ofertas** del Pasajero: bolsa de oportunidades laborales en
/// transporte y movilidad estilo Computrabajo, con estética futurista ordenada
/// y descansada a la vista.
class PantallaOfertasPasajero extends StatefulWidget {
  const PantallaOfertasPasajero({super.key});

  @override
  State<PantallaOfertasPasajero> createState() =>
      _PantallaOfertasPasajeroState();
}

class _PantallaOfertasPasajeroState extends State<PantallaOfertasPasajero> {
  static const List<String> _categorias = ['Todas', 'Conductores', 'Operaciones'];

  static const List<_OfertaLaboralDemo> _ofertas = [
    _OfertaLaboralDemo(
      id: 'of-01',
      cargo: 'Conductor de bus urbano',
      empresa: 'Transportes del Valle S.A.S.',
      ciudad: 'Cali',
      salario: '\$2.450.000 COP / mes',
      jornada: 'Tiempo completo',
      categoria: 'Conductores',
    ),
    _OfertaLaboralDemo(
      id: 'of-02',
      cargo: 'Operador de monitoreo GPS',
      empresa: 'Expreso Sabana Ltda.',
      ciudad: 'Bogotá',
      salario: '\$2.100.000 COP / mes',
      jornada: 'Turnos rotativos',
      categoria: 'Operaciones',
    ),
    _OfertaLaboralDemo(
      id: 'of-03',
      cargo: 'Conductor particular aliado',
      empresa: 'Red BusVeeret',
      ciudad: 'Nacional',
      salario: 'Ingresos flexibles',
      jornada: 'Horario libre',
      categoria: 'Conductores',
    ),
    _OfertaLaboralDemo(
      id: 'of-04',
      cargo: 'Auxiliar de despacho de flota',
      empresa: 'MetroRuta Occidente',
      ciudad: 'Medellín',
      salario: '\$1.850.000 COP / mes',
      jornada: 'Presencial',
      categoria: 'Operaciones',
    ),
  ];

  final _busquedaCtrl = TextEditingController();
  final Set<String> _postuladas = {};
  String _categoriaActiva = 'Todas';

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  List<_OfertaLaboralDemo> get _ofertasFiltradas {
    final consulta = _busquedaCtrl.text.trim().toLowerCase();
    return _ofertas.where((oferta) {
      final coincideCategoria =
          _categoriaActiva == 'Todas' || oferta.categoria == _categoriaActiva;
      final coincideTexto = consulta.isEmpty ||
          oferta.cargo.toLowerCase().contains(consulta) ||
          oferta.empresa.toLowerCase().contains(consulta) ||
          oferta.ciudad.toLowerCase().contains(consulta);
      return coincideCategoria && coincideTexto;
    }).toList();
  }

  void _postularse(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_postuladas.contains(id)) {
        _postuladas.remove(id);
      } else {
        _postuladas.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lista = _ofertasFiltradas;

    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF071428),
                  Color(0xFF040B16),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ofertas',
                            style: GoogleFonts.barlow(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Vacantes verificadas en transporte y movilidad.',
                            style: GoogleFonts.barlow(
                              color: const Color(0xFF94A3B8),
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Buscador minimalista translúcido
                          TextField(
                            controller: _busquedaCtrl,
                            onChanged: (_) => setState(() {}),
                            style: GoogleFonts.barlow(
                              color: Colors.white,
                              fontSize: 14.5,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Buscar cargo, empresa o ciudad',
                              hintStyle: GoogleFonts.barlow(
                                color: const Color(0xFF7C92AE),
                                fontSize: 14,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: Color(0xFF7DD3FC),
                                size: 20,
                              ),
                              filled: true,
                              fillColor: const Color(0xFF0A172B)
                                  .withValues(alpha: 0.90),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: const Color(0xFF7DD3FC)
                                      .withValues(alpha: 0.18),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: Color(0xFF38BDF8),
                                  width: 1.2,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Filtros ordenados
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _categorias.map((cat) {
                              final activa = cat == _categoriaActiva;
                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _categoriaActiva = cat);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: activa
                                        ? const Color(0xFF1D7AFC)
                                            .withValues(alpha: 0.28)
                                        : const Color(0xFF0A172B),
                                    border: Border.all(
                                      color: activa
                                          ? const Color(0xFF38BDF8)
                                          : const Color(0xFF7DD3FC)
                                              .withValues(alpha: 0.16),
                                    ),
                                  ),
                                  child: Text(
                                    cat,
                                    style: GoogleFonts.barlow(
                                      color: activa
                                          ? Colors.white
                                          : const Color(0xFF94A3B8),
                                      fontSize: 13,
                                      fontWeight: activa
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: lista.isEmpty
                          ? Center(
                              child: Text(
                                'No hay vacantes que coincidan con tu búsqueda.',
                                style: GoogleFonts.barlow(
                                  color: const Color(0xFF94A3B8),
                                  fontSize: 14,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
                              itemCount: lista.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final oferta = lista[index];
                                final postulado =
                                    _postuladas.contains(oferta.id);

                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: const Color(0xFF0A172B)
                                        .withValues(alpha: 0.88),
                                    border: Border.all(
                                      color: postulado
                                          ? const Color(0xFF34D399)
                                              .withValues(alpha: 0.45)
                                          : const Color(0xFF7DD3FC)
                                              .withValues(alpha: 0.16),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        oferta.cargo,
                                        style: GoogleFonts.barlow(
                                          color: Colors.white,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${oferta.empresa} · ${oferta.ciudad}',
                                        style: GoogleFonts.barlow(
                                          color: const Color(0xFF94A3B8),
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  oferta.salario,
                                                  style: GoogleFonts.barlow(
                                                    color:
                                                        const Color(0xFF7DD3FC),
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                Text(
                                                  oferta.jornada,
                                                  style: GoogleFonts.barlow(
                                                    color:
                                                        const Color(0xFF7C92AE),
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () => _postularse(oferta.id),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 9,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(22),
                                                gradient: postulado
                                                    ? null
                                                    : const LinearGradient(
                                                        colors: [
                                                          Color(0xFF2484FF),
                                                          Color(0xFF0B52DE),
                                                        ],
                                                      ),
                                                color: postulado
                                                    ? const Color(0xFF064E3B)
                                                        .withValues(alpha: 0.65)
                                                    : null,
                                                border: Border.all(
                                                  color: postulado
                                                      ? const Color(0xFF34D399)
                                                          .withValues(
                                                            alpha: 0.60,
                                                          )
                                                      : const Color(0xFF93C5FD)
                                                          .withValues(
                                                            alpha: 0.36,
                                                          ),
                                                ),
                                              ),
                                              child: Text(
                                                postulado
                                                    ? 'Postulado'
                                                    : 'Postularme',
                                                style: GoogleFonts.barlow(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
