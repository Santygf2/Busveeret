import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/tipografia_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../flota_bus/modelos/modelos_flota_bus.dart';
import 'aviso_empresa.dart';
import 'movimiento_empresa.dart';
import 'turnos_conductor.dart';

/// Datos que la hoja entrega al guardar un conductor.
typedef DatosConductor = ({
  String cedula,
  String nombre,
  List<TurnoHorario> turnos,
  String? rutaHabitualId,
});

/// Hoja inferior para registrar o editar un conductor de bus.
///
/// Si [conductor] es `null` registra uno nuevo. [alGuardar] hace la llamada al
/// repositorio: si lanza [ExcepcionApi], el error se muestra dentro de la hoja.
class HojaConductor extends StatefulWidget {
  const HojaConductor({
    super.key,
    required this.rutas,
    required this.alGuardar,
    this.conductor,
  });

  static const int maximoTurnos = 6;

  final ConductorBus? conductor;
  final List<RutaBus> rutas;
  final Future<void> Function(DatosConductor datos) alGuardar;

  /// Abre la hoja; devuelve `true` si se guardó.
  static Future<bool?> mostrar(
    BuildContext context, {
    required List<RutaBus> rutas,
    required Future<void> Function(DatosConductor datos) alGuardar,
    ConductorBus? conductor,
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
      builder: (_) => HojaConductor(
        conductor: conductor,
        rutas: rutas,
        alGuardar: alGuardar,
      ),
    );
  }

  @override
  State<HojaConductor> createState() => _HojaConductorState();
}

class _HojaConductorState extends State<HojaConductor> {
  final _llave = GlobalKey<FormState>();
  late final TextEditingController _cedulaCtrl;
  late final TextEditingController _nombreCtrl;
  late List<TurnoHorario> _turnos;
  late List<Key> _llavesTurnos;
  String? _rutaId;

  bool _guardando = false;
  bool _intentoGuardar = false;
  String? _error;
  String? _errorCedula;
  String? _cedulaRechazada;

  bool get _esEdicion => widget.conductor != null;

  @override
  void initState() {
    super.initState();
    final c = widget.conductor;
    _cedulaCtrl = TextEditingController(text: c?.cedula ?? '');
    _nombreCtrl = TextEditingController(text: c?.nombre ?? '');
    _turnos = c != null && c.horariosTurno.isNotEmpty
        ? List.of(c.horariosTurno)
        : [const TurnoHorario(horaInicio: '06:00', horaFin: '14:00')];
    _llavesTurnos = [for (final _ in _turnos) UniqueKey()];
    final rutaActual = c?.rutaHabitualId;
    _rutaId = widget.rutas.any((r) => r.id == rutaActual) ? rutaActual : null;
    if (!_esEdicion && _rutaId == null && widget.rutas.isNotEmpty) {
      _rutaId = widget.rutas.first.id;
    }
  }

  @override
  void dispose() {
    _cedulaCtrl.dispose();
    _nombreCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _intentoGuardar = true);
    final formularioValido = _llave.currentState?.validate() ?? false;
    final erroresTurnos = TurnosConductor.validar(_turnos);
    if (!formularioValido || erroresTurnos.any((e) => e != null)) return;

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.alGuardar((
        cedula: _cedulaCtrl.text.trim(),
        nombre: _nombreCtrl.text.trim(),
        turnos: List.unmodifiable(_turnos),
        rutaHabitualId: _rutaId,
      ));
      if (mounted) Navigator.of(context).pop(true);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.codigoEstado == 409 && !_esEdicion) {
          _errorCedula = e.mensaje;
          _cedulaRechazada = _cedulaCtrl.text.trim();
        } else {
          _error = e.mensaje;
        }
      });
      _llave.currentState?.validate();
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  String? _validarCedula(String? valor) {
    final base = ValidadoresFormulario.validarCedula(valor);
    if (base != null) return base;
    if (_errorCedula != null && valor?.trim() == _cedulaRechazada) {
      return _errorCedula;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final teclado = MediaQuery.viewInsetsOf(context).bottom;
    final errores = _intentoGuardar
        ? TurnosConductor.validar(_turnos)
        : List<String?>.filled(_turnos.length, null);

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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _esEdicion ? 'Editar conductor' : 'Nuevo conductor',
                    style: tema.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _esEdicion
                        ? 'La cédula no cambia: es con la que el conductor entra a la app.'
                        : 'Entrará a la app con su cédula y el código de tu empresa.',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  if (_esEdicion)
                    _CedulaFija(cedula: widget.conductor!.cedula)
                  else
                    CampoEntradaBusveeret(
                      etiqueta: 'Cédula',
                      maximoCaracteres: 30,
                      controlador: _cedulaCtrl,
                      tipoTeclado: TextInputType.number,
                      usarCifrasTabulares: true,
                      habilitado: !_guardando,
                      formateadores: [FilteringTextInputFormatter.digitsOnly],
                      validador: _validarCedula,
                    ),
                  const SizedBox(height: 14),
                  CampoEntradaBusveeret(
                    etiqueta: 'Nombre completo',
                    maximoCaracteres: 120,
                    controlador: _nombreCtrl,
                    textoSugerencia: 'Carlos Ramírez',
                    habilitado: !_guardando,
                    validador: (v) =>
                        ValidadoresFormulario.validarTextoRequerido(
                          v,
                          etiqueta: 'el nombre del conductor',
                        ),
                  ),
                  const SizedBox(height: 14),
                  _SelectorRuta(
                    rutas: widget.rutas,
                    rutaId: _rutaId,
                    permitirSinRuta:
                        !_esEdicion || widget.conductor?.rutaHabitualId == null,
                    habilitado: !_guardando,
                    alCambiar: (id) => setState(() => _rutaId = id),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Turnos',
                          style: tema.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        '${_turnos.length} de ${HojaConductor.maximoTurnos}',
                        style: TipografiaBusveeret.credencialTabular(
                          color:
                              tema.textTheme.labelMedium?.color ??
                              tema.colorScheme.onSurface,
                          tamano: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < _turnos.length; i++) ...[
                    _EditorTurno(
                      key: _llavesTurnos[i],
                      numero: i + 1,
                      turno: _turnos[i],
                      error: errores[i],
                      habilitado: !_guardando,
                      alCambiar: (t) => setState(() => _turnos[i] = t),
                      alQuitar: _turnos.length > 1
                          ? () => setState(() {
                              _turnos.removeAt(i);
                              _llavesTurnos.removeAt(i);
                            })
                          : null,
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (_turnos.length < HojaConductor.maximoTurnos)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _guardando
                            ? null
                            : () => setState(() {
                                _turnos.add(
                                  const TurnoHorario(
                                    horaInicio: '14:00',
                                    horaFin: '22:00',
                                  ),
                                );
                                _llavesTurnos.add(UniqueKey());
                              }),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Agregar turno'),
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    AvisoEmpresa(texto: _error!),
                    const SizedBox(height: 14),
                  ],
                  PresionableEmpresa(
                    child: BotonAccionBusveeret(
                      etiqueta: _esEdicion
                          ? 'Guardar cambios'
                          : 'Guardar conductor',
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

class _SelectorRuta extends StatelessWidget {
  const _SelectorRuta({
    required this.rutas,
    required this.rutaId,
    required this.permitirSinRuta,
    required this.habilitado,
    required this.alCambiar,
  });

  final List<RutaBus> rutas;
  final String? rutaId;
  final bool permitirSinRuta;
  final bool habilitado;
  final ValueChanged<String?> alCambiar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ruta habitual',
          style: tema.textTheme.labelLarge?.copyWith(
            color: tema.colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String?>(
          initialValue: rutaId,
          isExpanded: true,
          borderRadius: BorderRadius.circular(14),
          dropdownColor: tema.colorScheme.surface,
          onChanged: habilitado ? alCambiar : null,
          items: [
            if (permitirSinRuta)
              const DropdownMenuItem<String?>(child: Text('Sin ruta asignada')),
            for (final ruta in rutas)
              DropdownMenuItem<String?>(
                value: ruta.id,
                child: Text(
                  ruta.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _EditorTurno extends StatelessWidget {
  const _EditorTurno({
    super.key,
    required this.numero,
    required this.turno,
    required this.error,
    required this.habilitado,
    required this.alCambiar,
    required this.alQuitar,
  });

  final int numero;
  final TurnoHorario turno;
  final String? error;
  final bool habilitado;
  final ValueChanged<TurnoHorario> alCambiar;
  final VoidCallback? alQuitar;

  Future<void> _elegirHora(BuildContext context, {required bool inicio}) async {
    final actual = TurnosConductor.aHora(
      inicio ? turno.horaInicio : turno.horaFin,
    );
    final elegida = await showTimePicker(
      context: context,
      initialTime: actual,
      helpText: inicio ? 'Inicio del turno' : 'Fin del turno',
      builder: (context, hijo) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: hijo!,
      ),
    );
    if (elegida == null) return;
    final texto = TurnosConductor.aTexto(elegida);
    alCambiar(
      TurnoHorario(
        horaInicio: inicio ? texto : turno.horaInicio,
        horaFin: inicio ? turno.horaFin : texto,
        diaSemana: turno.diaSemana,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colorBorde = error != null
        ? tema.colorScheme.error
        : tema.colorScheme.outline;

    return AnimatedContainer(
      duration: MovimientoEmpresa.duracion(context, MovimientoEmpresa.paso),
      curve: MovimientoEmpresa.salida,
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Turno $numero', style: tema.textTheme.labelLarge),
              ),
              if (alQuitar != null)
                IconButton(
                  tooltip: 'Quitar turno $numero',
                  visualDensity: VisualDensity.compact,
                  onPressed: habilitado ? alQuitar : null,
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _BotonHora(
                        etiqueta: 'Inicio',
                        hora: turno.horaInicio,
                        habilitado: habilitado,
                        alPresionar: () => _elegirHora(context, inicio: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _BotonHora(
                        etiqueta: 'Fin',
                        hora: turno.horaFin,
                        habilitado: habilitado,
                        alPresionar: () => _elegirHora(context, inicio: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  initialValue: turno.diaSemana,
                  isExpanded: true,
                  borderRadius: BorderRadius.circular(14),
                  dropdownColor: tema.colorScheme.surface,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.event_repeat_rounded, size: 19),
                  ),
                  onChanged: habilitado
                      ? (dia) => alCambiar(
                          TurnoHorario(
                            horaInicio: turno.horaInicio,
                            horaFin: turno.horaFin,
                            diaSemana: dia,
                          ),
                        )
                      : null,
                  items: [
                    const DropdownMenuItem<int?>(child: Text('Todos los días')),
                    for (var d = 0; d < 7; d++)
                      DropdownMenuItem<int?>(
                        value: d,
                        child: Text('Solo ${TurnosConductor.dias[d]}'),
                      ),
                  ],
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: tema.textTheme.labelMedium?.copyWith(
                      color: tema.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BotonHora extends StatelessWidget {
  const _BotonHora({
    required this.etiqueta,
    required this.hora,
    required this.habilitado,
    required this.alPresionar,
  });

  final String etiqueta;
  final String hora;
  final bool habilitado;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      button: true,
      label: '$etiqueta del turno: $hora. Cambiar hora',
      excludeSemantics: true,
      child: PresionableEmpresa(
        child: Material(
          color:
              tema.inputDecorationTheme.fillColor ??
              tema.colorScheme.surfaceContainerHighest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: tema.colorScheme.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: habilitado ? alPresionar : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(etiqueta, style: tema.textTheme.labelMedium),
                  const SizedBox(height: 2),
                  Text(
                    hora,
                    style: TipografiaBusveeret.cifraDestacada(
                      color: tema.colorScheme.onSurface,
                      tamano: 24,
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

class _CedulaFija extends StatelessWidget {
  const _CedulaFija({required this.cedula});

  final String cedula;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      children: [
        Icon(
          Icons.lock_outline_rounded,
          size: 18,
          color: tema.textTheme.bodyMedium?.color,
        ),
        const SizedBox(width: 8),
        Text('Cédula', style: tema.textTheme.bodyMedium),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            cedula,
            textAlign: TextAlign.end,
            style: TipografiaBusveeret.credencialTabular(
              color: tema.colorScheme.onSurface,
              tamano: 17,
            ),
          ),
        ),
      ],
    );
  }
}
