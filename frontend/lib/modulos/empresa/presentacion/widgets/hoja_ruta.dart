import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../dominio/mensajes_error_empresa.dart';
import 'pestanas_panel_empresa.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../datos/repositorio_rutas_empresa.dart';
import 'aviso_empresa.dart';
import 'movimiento_empresa.dart';
import 'trazado_ruta.dart';

/// Hoja inferior para crear o editar una ruta de bus con su trazado y paradas.
class HojaRuta extends StatefulWidget {
  const HojaRuta({super.key, required this.alGuardar, this.ruta});

  final RutaBus? ruta;
  final Future<void> Function(DatosRuta datos) alGuardar;

  /// Abre la hoja; devuelve `true` si se guardó.
  static Future<bool?> mostrar(
    BuildContext context, {
    required Future<void> Function(DatosRuta datos) alGuardar,
    RutaBus? ruta,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => HojaRuta(ruta: ruta, alGuardar: alGuardar),
    );
  }

  @override
  State<HojaRuta> createState() => _HojaRutaState();
}

class _ParadaEditable {
  _ParadaEditable({
    required this.punto,
    required String nombre,
    String? referencia,
    this.id,
  }) : nombre = TextEditingController(text: nombre),
       referencia = TextEditingController(text: referencia ?? '');

  final CoordenadaGeo punto;
  final String? id;
  final TextEditingController nombre;
  final TextEditingController referencia;
  final Key llave = UniqueKey();

  void liberar() {
    nombre.dispose();
    referencia.dispose();
  }
}

class _HojaRutaState extends State<HojaRuta> {
  final _llave = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _origenCtrl;
  late final TextEditingController _destinoCtrl;
  late final TextEditingController _tarifaCtrl;
  late final TextEditingController _duracionCtrl;

  late List<CoordenadaGeo> _trazado;
  late List<_ParadaEditable> _paradas;
  late bool _usaParadas;
  ModoEditorTrazado _modo = ModoEditorTrazado.trazar;

  bool _guardando = false;
  bool _intentoGuardar = false;
  String? _error;

  bool get _esEdicion => widget.ruta != null;

  @override
  void initState() {
    super.initState();
    final r = widget.ruta;
    _nombreCtrl = TextEditingController(text: r?.nombre ?? '');
    _origenCtrl = TextEditingController(text: r?.origen ?? '');
    _destinoCtrl = TextEditingController(text: r?.destino ?? '');
    _tarifaCtrl = TextEditingController(text: '${r?.tarifaCop ?? 2900}');
    _duracionCtrl = TextEditingController(
      text: '${r?.duracionEstimadaMin ?? 45}',
    );
    _trazado = List.of(r?.geometria ?? const <CoordenadaGeo>[]);
    _usaParadas = r?.usaParadas ?? true;
    _paradas = [
      for (final p in r?.paradas ?? const <ParadaBus>[])
        _ParadaEditable(
          punto: CoordenadaGeo(latitud: p.latitud, longitud: p.longitud),
          nombre: p.nombre,
          referencia: p.referencia,
          id: p.id,
        ),
    ];
    _ordenarParadas();
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _origenCtrl.dispose();
    _destinoCtrl.dispose();
    _tarifaCtrl.dispose();
    _duracionCtrl.dispose();
    for (final p in _paradas) {
      p.liberar();
    }
    super.dispose();
  }

  static bool _mismoPunto(CoordenadaGeo a, CoordenadaGeo b) =>
      (a.latitud - b.latitud).abs() < 1e-7 &&
      (a.longitud - b.longitud).abs() < 1e-7;

  /// Índice del vértice del trazado más cercano a [punto].
  int _posicionEnTrazado(CoordenadaGeo punto) {
    var mejor = 0;
    var mejorDistancia = double.infinity;
    for (var i = 0; i < _trazado.length; i++) {
      final d = MedidasTrazado.metrosEntre(_trazado[i], punto);
      if (d < mejorDistancia) {
        mejor = i;
        mejorDistancia = d;
      }
    }
    return mejor;
  }

  void _ordenarParadas() {
    _paradas.sort(
      (a, b) =>
          _posicionEnTrazado(a.punto).compareTo(_posicionEnTrazado(b.punto)),
    );
  }

  void _agregarPunto(CoordenadaGeo punto) {
    setState(() => _trazado = [..._trazado, punto]);
  }

  void _quitarUltimoPunto() {
    if (_trazado.isEmpty) return;
    final ultimo = _trazado.last;
    setState(() {
      _trazado = _trazado.sublist(0, _trazado.length - 1);
      final sigueEnTrazado = _trazado.any((p) => _mismoPunto(p, ultimo));
      if (!sigueEnTrazado) {
        _paradas.removeWhere((p) {
          final quitar = _mismoPunto(p.punto, ultimo);
          if (quitar) p.liberar();
          return quitar;
        });
      }
    });
  }

  void _limpiarTrazado() {
    setState(() {
      _trazado = const [];
      for (final p in _paradas) {
        p.liberar();
      }
      _paradas = [];
    });
  }

  /// "Parada Calipso" si ya hay origen o destino; vacío si no, para no
  /// dejar un nombre genérico que pase la validación.
  static String _nombreSugerido(String lugar) =>
      lugar.trim().isEmpty ? '' : 'Parada ${lugar.trim()}';

  void _alternarParada(int indiceVertice) {
    final punto = _trazado[indiceVertice];
    setState(() {
      final existente = _paradas.indexWhere((p) => _mismoPunto(p.punto, punto));
      if (existente != -1) {
        _paradas.removeAt(existente).liberar();
      } else {
        _paradas.add(
          _ParadaEditable(
            punto: punto,
            nombre: indiceVertice == 0
                ? _nombreSugerido(_origenCtrl.text)
                : indiceVertice == _trazado.length - 1
                ? _nombreSugerido(_destinoCtrl.text)
                : '',
          ),
        );
        _ordenarParadas();
      }
    });
  }

  String? get _errorTrazado {
    if (_trazado.length < 2) {
      return 'Toca el mapa al menos dos veces: el origen (A) y el destino (B).';
    }
    if (_usaParadas && _paradas.length < 2) {
      return 'Con paradas oficiales, marca al menos 2 paradas en el trazado.';
    }
    return null;
  }

  Future<void> _guardar() async {
    setState(() => _intentoGuardar = true);
    final valido = _llave.currentState?.validate() ?? false;
    if (!valido || _errorTrazado != null) return;

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.alGuardar((
        nombre: _nombreCtrl.text.trim(),
        origen: _origenCtrl.text.trim(),
        destino: _destinoCtrl.text.trim(),
        tarifaCop: int.parse(_tarifaCtrl.text),
        duracionEstimadaMin: int.parse(_duracionCtrl.text),
        usaParadas: _usaParadas,
        trazado: List.unmodifiable(_trazado),
        paradas: [
          for (var i = 0; i < _paradas.length; i++)
            ParadaBus(
              id: _paradas[i].id,
              nombre: _paradas[i].nombre.text.trim(),
              latitud: _paradas[i].punto.latitud,
              longitud: _paradas[i].punto.longitud,
              orden: i + 1,
              referencia: _paradas[i].referencia.text.trim().isEmpty
                  ? null
                  : _paradas[i].referencia.text.trim(),
            ),
        ],
      ));
      if (mounted) Navigator.of(context).pop(true);
    } on ExcepcionApi catch (e) {
      if (mounted) setState(() => _error = e.mensajeClaro);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  String? _validarEntero(String? v, String etiqueta, int minimo, int maximo) {
    final n = int.tryParse(v ?? '');
    if (n == null) return 'Ingresa $etiqueta.';
    if (n < minimo || n > maximo) {
      return 'Debe estar entre $minimo y $maximo.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final teclado = MediaQuery.viewInsetsOf(context).bottom;
    final errorTrazado = _intentoGuardar ? _errorTrazado : null;
    final paradasCoordenadas = [for (final p in _paradas) p.punto];

    return Padding(
      padding: EdgeInsets.only(bottom: teclado),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Form(
              key: _llave,
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _esEdicion ? 'Editar ruta' : 'Nueva ruta de bus',
                    style: tema.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Los pasajeros ven el recorrido y las paradas tal como los dejes aquí.',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  CampoEntradaBusveeret(
                    etiqueta: 'Nombre de la ruta',
                    maximoCaracteres: 120,
                    controlador: _nombreCtrl,
                    textoSugerencia: 'Ruta E21 - Norte Sur',
                    habilitado: !_guardando,
                    validador: (v) =>
                        ValidadoresFormulario.validarTextoRequerido(
                          v,
                          etiqueta: 'el nombre de la ruta',
                        ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: CampoEntradaBusveeret(
                          etiqueta: 'Origen (A)',
                          maximoCaracteres: 120,
                          controlador: _origenCtrl,
                          textoSugerencia: 'Terminal Menga',
                          habilitado: !_guardando,
                          validador: (v) =>
                              ValidadoresFormulario.validarTextoRequerido(
                                v,
                                etiqueta: 'el origen',
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CampoEntradaBusveeret(
                          etiqueta: 'Destino (B)',
                          maximoCaracteres: 120,
                          controlador: _destinoCtrl,
                          textoSugerencia: 'Universidades',
                          habilitado: !_guardando,
                          validador: (v) =>
                              ValidadoresFormulario.validarTextoRequerido(
                                v,
                                etiqueta: 'el destino',
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: CampoEntradaBusveeret(
                          etiqueta: 'Tarifa (COP)',
                          controlador: _tarifaCtrl,
                          tipoTeclado: TextInputType.number,
                          usarCifrasTabulares: true,
                          habilitado: !_guardando,
                          formateadores: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validador: (v) =>
                              _validarEntero(v, 'la tarifa', 0, 50000),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CampoEntradaBusveeret(
                          etiqueta: 'Duración (min)',
                          controlador: _duracionCtrl,
                          tipoTeclado: TextInputType.number,
                          usarCifrasTabulares: true,
                          habilitado: !_guardando,
                          formateadores: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validador: (v) =>
                              _validarEntero(v, 'la duración', 1, 600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('Recorrido', style: tema.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    _modo == ModoEditorTrazado.trazar
                        ? 'Toca el mapa en orden, desde el origen hasta el destino.'
                        : 'Toca un punto del recorrido para marcarlo o quitarlo como parada.',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  if (_usaParadas) ...[
                    PestanasPanelEmpresa<ModoEditorTrazado>(
                      pestanas: const [
                        PestanaPanelEmpresa(
                          valor: ModoEditorTrazado.trazar,
                          etiqueta: 'Trazar',
                        ),
                        PestanaPanelEmpresa(
                          valor: ModoEditorTrazado.paradas,
                          etiqueta: 'Marcar paradas',
                        ),
                      ],
                      seleccionada: _modo,
                      alSeleccionar: (m) => setState(() => _modo = m),
                    ),
                    const SizedBox(height: 10),
                  ],
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: errorTrazado != null
                            ? tema.colorScheme.error
                            : tema.colorScheme.outline,
                      ),
                    ),
                    child: EditorTrazadoRuta(
                      trazado: _trazado,
                      paradas: paradasCoordenadas,
                      modo: _usaParadas ? _modo : ModoEditorTrazado.trazar,
                      alAgregarPunto: _agregarPunto,
                      alAlternarParada: _alternarParada,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _trazado.isEmpty
                              ? 'Sin puntos todavía'
                              : '${_trazado.length} puntos · ${MedidasTrazado.longitudTexto(_trazado)}',
                          style: tema.textTheme.labelMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Quitar último punto',
                        onPressed: _trazado.isEmpty || _guardando
                            ? null
                            : _quitarUltimoPunto,
                        icon: const Icon(Icons.undo_rounded),
                      ),
                      IconButton(
                        tooltip: 'Borrar recorrido',
                        onPressed: _trazado.isEmpty || _guardando
                            ? null
                            : _limpiarTrazado,
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                  if (errorTrazado != null)
                    Text(
                      errorTrazado,
                      style: tema.textTheme.labelMedium?.copyWith(
                        color: tema.colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 16),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _usaParadas,
                    onChanged: _guardando
                        ? null
                        : (v) => setState(() {
                            _usaParadas = v;
                            if (!v) _modo = ModoEditorTrazado.trazar;
                          }),
                    title: Text(
                      'Paradas oficiales',
                      style: tema.textTheme.titleSmall?.copyWith(
                        color: tema.colorScheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      _usaParadas
                          ? 'El bus solo recoge y deja pasajeros en las paradas marcadas.'
                          : 'Abordaje libre: el pasajero puede subir en cualquier punto del recorrido.',
                      style: tema.textTheme.bodyMedium,
                    ),
                  ),
                  if (_usaParadas) ...[
                    const SizedBox(height: 8),
                    if (_paradas.isEmpty)
                      AvisoEmpresa(
                        texto: _trazado.length < 2
                            ? 'Primero traza el recorrido; luego marca las paradas sobre él.'
                            : 'Pasa a "Marcar paradas" y toca los puntos donde el bus se detiene.',
                        tono: TonoAvisoEmpresa.informativo,
                      ),
                    for (var i = 0; i < _paradas.length; i++)
                      _FilaParada(
                        key: _paradas[i].llave,
                        numero: i + 1,
                        parada: _paradas[i],
                        habilitado: !_guardando,
                        alQuitar: () =>
                            setState(() => _paradas.removeAt(i).liberar()),
                      ),
                  ],
                  const SizedBox(height: 20),
                  if (_error != null) ...[
                    AvisoEmpresa(texto: _error!),
                    const SizedBox(height: 14),
                  ],
                  PresionableEmpresa(
                    child: BotonAccionBusveeret(
                      etiqueta: _esEdicion ? 'Guardar ruta' : 'Crear ruta',
                      icono: Icons.check_rounded,
                      cargando: _guardando,
                      alPresionar: _guardar,
                    ),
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

class _FilaParada extends StatelessWidget {
  const _FilaParada({
    super.key,
    required this.numero,
    required this.parada,
    required this.habilitado,
    required this.alQuitar,
  });

  final int numero;
  final _ParadaEditable parada;
  final bool habilitado;
  final VoidCallback alQuitar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 34),
            child: CircleAvatar(
              radius: 13,
              backgroundColor: tema.colorScheme.onSurface,
              child: Text(
                '$numero',
                style: tema.textTheme.labelMedium?.copyWith(
                  color: tema.colorScheme.surface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CampoEntradaBusveeret(
                  etiqueta: 'Parada $numero',
                  maximoCaracteres: 120,
                  controlador: parada.nombre,
                  textoSugerencia: 'Estación Universidades',
                  habilitado: habilitado,
                  validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                    v,
                    etiqueta: 'el nombre de la parada',
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: parada.referencia,
                  enabled: habilitado,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'Referencia (opcional): frente a…',
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 28),
            child: IconButton(
              tooltip: 'Quitar parada $numero',
              onPressed: habilitado ? alQuitar : null,
              icon: const Icon(
                Icons.close_rounded,
                size: 19,
                color: ColoresBusveeret.tintaClaraSecundaria,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
