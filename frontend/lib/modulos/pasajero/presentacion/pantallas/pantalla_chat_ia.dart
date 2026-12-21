import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../reportes_ia/datos/repositorio_reportes_ia.dart';
import '../../../reportes_ia/modelos/modelos_reportes_ia.dart';

class _TurnoChat {
  const _TurnoChat({
    required this.esUsuario,
    required this.texto,
    this.esDominioTransporte = true,
    this.paradas = const [],
  });

  final bool esUsuario;
  final String texto;
  final bool esDominioTransporte;
  final List<ParadaRecomendada> paradas;
}

/// Pantalla de Chat IA exclusivamente acotado a transporte y rutas reales (Tarea 4.3).
class PantallaChatIaTransporte extends ConsumerStatefulWidget {
  const PantallaChatIaTransporte({
    super.key,
    this.mostrarAppBar = true,
  });

  final bool mostrarAppBar;

  @override
  ConsumerState<PantallaChatIaTransporte> createState() =>
      _PantallaChatIaTransporteState();
}

class _PantallaChatIaTransporteState
    extends ConsumerState<PantallaChatIaTransporte> {
  final _mensajeCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_TurnoChat> _mensajes = [
    const _TurnoChat(
      esUsuario: false,
      texto:
          'Hola, soy el asistente de rutas de Busveeret. Pregúntame dónde abordar un bus, cuál parada te queda más cerca o qué ruta cubre tu destino.',
    ),
  ];

  bool _enviando = false;

  static const _sugerencias = [
    '¿Dónde tomo el bus hacia Universidades?',
    '¿Cuál es la parada más cercana?',
  ];

  @override
  void dispose() {
    _mensajeCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _desplazarAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      }
    });
  }

  Future<void> _enviarConsulta([String? textoDirecto]) async {
    final texto = (textoDirecto ?? _mensajeCtrl.text).trim();
    if (texto.length < 2 || _enviando) return;

    _mensajeCtrl.clear();
    setState(() {
      _mensajes.add(_TurnoChat(esUsuario: true, texto: texto));
      _enviando = true;
    });

    try {
      final respuesta = await ref
          .read(proveedorRepositorioReportesIa)
          .consultarAsistenteTransporte(
            mensaje: texto,
            latitud: 3.4320,
            longitud: -76.5340,
          );
      if (!mounted) return;
      setState(() {
        _mensajes.add(
          _TurnoChat(
            esUsuario: false,
            texto: respuesta.respuesta,
            esDominioTransporte: respuesta.esDominioTransporte,
            paradas: respuesta.paradasRecomendadas,
          ),
        );
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() {
        _mensajes.add(
          _TurnoChat(
            esUsuario: false,
            texto: e.mensaje,
            esDominioTransporte: false,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _enviando = false);
        _desplazarAlFinal();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: widget.mostrarAppBar
          ? AppBar(
              leading: IconButton(
                tooltip: 'Volver',
                onPressed: () => context.pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              title: const Text('Asistente de rutas'),
            )
          : null,
      body: SafeArea(
        bottom: widget.mostrarAppBar,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 10),
                  child: EncabezadoMarcaBusveeret(
                    accionDerecha: InsigniaEstado(
                      texto: 'Solo transporte',
                      tono: TonoInsigniaEstado.informativo,
                    ),
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    itemCount: _mensajes.length,
                    itemBuilder: (context, index) {
                      final turno = _mensajes[index];
                      return _BurbujaChatTransporte(turno: turno);
                    },
                  ),
                ),
                if (_mensajes.length == 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _sugerencias
                          .map(
                            (s) => ActionChip(
                              label: Text(s),
                              onPressed: () => _enviarConsulta(s),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _mensajeCtrl,
                          enabled: !_enviando,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _enviarConsulta(),
                          decoration: const InputDecoration(
                            hintText: 'Pregunta por rutas, paradas o destinos...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _enviando ? null : () => _enviarConsulta(),
                          style: FilledButton.styleFrom(
                            backgroundColor: tema.colorScheme.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _enviando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Enviar'),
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

class _BurbujaChatTransporte extends StatelessWidget {
  const _BurbujaChatTransporte({required this.turno});

  final _TurnoChat turno;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final fondo = turno.esUsuario
        ? ColoresBusveeret.rutaCianFondo
        : (!turno.esDominioTransporte
            ? ColoresBusveeret.turnoAmbarFondo
            : tema.colorScheme.surface);
    final textoColor = tema.colorScheme.onSurface;

    return Align(
      alignment: turno.esUsuario ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        constraints: const BoxConstraints(maxWidth: 400),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: turno.esUsuario
                ? ColoresBusveeret.rutaCianCabina.withValues(alpha: 0.45)
                : (turno.esDominioTransporte
                    ? tema.colorScheme.outline
                    : ColoresBusveeret.turnoAmbar.withValues(alpha: 0.4)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              turno.texto,
              style: tema.textTheme.bodyMedium?.copyWith(color: textoColor),
            ),
            if (turno.paradas.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final parada in turno.paradas)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ColoresBusveeret.rutaCianFondo,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${parada.nombreRuta} · ${parada.paradaCercana ?? parada.origen} (${parada.distanciaMetros.round()} m)',
                    style: tema.textTheme.labelMedium?.copyWith(
                      color: ColoresBusveeret.tintaClara,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
