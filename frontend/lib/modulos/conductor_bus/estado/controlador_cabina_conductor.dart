import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/red/cliente_api.dart';
import '../../autenticacion/estado/controlador_sesion.dart';
import '../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';
import '../../reportes_ia/datos/repositorio_reportes_ia.dart';
import '../../reportes_ia/modelos/modelos_reportes_ia.dart';

/// Marcador interno para distinguir "no cambiar" de "poner en null" en [EstadoCabinaConductor.copiarCon].
const Object _sinCambio = Object();

/// Códigos del backend que indican que el viaje ya no está en curso en el servidor.
const Set<String> codigosViajeNoActivo = {
  'SIN_VIAJE_ACTIVO',
  'VIAJE_NO_ACTIVO',
};

/// Código del backend cuando el conductor ya tiene un viaje en curso.
const String codigoViajeYaEnCurso = 'VIAJE_YA_EN_CURSO';

/// Cada cuánto se consulta la ruta mientras está en curso, para detectar desvíos de la empresa.
const Duration intervaloActualizacionRuta = Duration(minutes: 1);

/// Resultado de volver a consultar la ruta.
enum ResultadoActualizacionRuta { conCambios, sinCambios, fallida }

/// Datos del recorrido que el conductor acaba de finalizar.
class ResumenRuta {
  const ResumenRuta({
    required this.nombreRuta,
    required this.duracion,
    required this.ubicacionesEnviadas,
    required this.anomaliasReportadas,
    this.conteoParcial = false,
  });

  final String nombreRuta;
  final Duration duracion;
  final int ubicacionesEnviadas;
  final int anomaliasReportadas;

  /// `true` si la ruta se recuperó a mitad de camino: los conteos solo incluyen
  /// lo hecho desde que se abrió esta cabina.
  final bool conteoParcial;
}

/// Estado inmutable de la Cabina del Conductor de Bus.
class EstadoCabinaConductor {
  const EstadoCabinaConductor({
    this.rutas = const [],
    this.turnos = const [],
    this.conductorId,
    this.rutaSeleccionadaId,
    this.viajeActivo,
    this.ultimaAnomaliaReportada,
    this.pulsosEnviados = 0,
    this.anomaliasReportadas = 0,
    this.viajeRecuperado = false,
    this.resumen,
    this.cargando = true,
    this.procesando = false,
    this.actualizandoRuta = false,
    this.error,
    this.errorActualizacion,
    this.aviso,
  });

  final List<RutaBus> rutas;
  final List<TurnoHorario> turnos;

  /// Id del conductor en sesión; `null` si se abrió la cabina sin sesión.
  final String? conductorId;
  final String? rutaSeleccionadaId;
  final ViajeBusActivo? viajeActivo;
  final ReporteIncidente? ultimaAnomaliaReportada;
  final int pulsosEnviados;

  /// Anomalías publicadas en la ruta en curso desde esta cabina.
  final int anomaliasReportadas;

  /// `true` si la ruta ya venía en curso al abrir la cabina.
  final bool viajeRecuperado;

  /// Resumen de la última ruta finalizada, hasta que el conductor lo cierre.
  final ResumenRuta? resumen;
  final bool cargando;
  final bool procesando;

  /// `true` mientras se vuelve a consultar la ruta para ver si hay desvíos.
  final bool actualizandoRuta;
  final String? error;

  /// Fallo al consultar la ruta; se borra solo cuando la consulta vuelve a funcionar.
  final String? errorActualizacion;

  /// Mensaje informativo que no es un error (por ejemplo, ruta recuperada).
  final String? aviso;

  /// `true` mientras el conductor tiene una ruta en curso.
  bool get enRuta => viajeActivo != null;

  /// Rutas que la empresa le asignó a este conductor.
  List<RutaBus> get rutasAsignadas {
    final id = conductorId;
    if (id == null) return rutas;
    return rutas.where((r) => r.conductoresAsignados.contains(id)).toList();
  }

  /// `true` si el conductor no tiene rutas fijas y se le muestran todas las de su empresa.
  bool get sinRutaAsignada => conductorId != null && rutasAsignadas.isEmpty;

  /// Rutas que se ofrecen en el selector: las asignadas o, si no tiene, todas las de su empresa.
  List<RutaBus> get rutasParaElegir => sinRutaAsignada ? rutas : rutasAsignadas;

  /// Ruta elegida en el selector (o la del viaje en curso).
  RutaBus? get rutaSeleccionada {
    if (rutaSeleccionadaId == null) return null;
    final coincidencia = rutas.where((r) => r.id == rutaSeleccionadaId);
    return coincidencia.isEmpty ? null : coincidencia.first;
  }

  /// Evalúa la regla de turno (10 min antes y fin antes del turno) para la ruta elegida.
  ResultadoValidacionTurno? validarTurno(DateTime ahora) {
    final ruta = rutaSeleccionada;
    if (ruta == null) return null;
    return ValidadorTurnoConductor.evaluar(
      turnos: turnos,
      duracionEstimadaMin: ruta.duracionEstimadaMin,
      ahora: ahora,
    );
  }

  EstadoCabinaConductor copiarCon({
    List<RutaBus>? rutas,
    List<TurnoHorario>? turnos,
    Object? conductorId = _sinCambio,
    Object? rutaSeleccionadaId = _sinCambio,
    Object? viajeActivo = _sinCambio,
    Object? ultimaAnomaliaReportada = _sinCambio,
    int? pulsosEnviados,
    int? anomaliasReportadas,
    bool? viajeRecuperado,
    Object? resumen = _sinCambio,
    bool? cargando,
    bool? procesando,
    bool? actualizandoRuta,
    Object? error = _sinCambio,
    Object? errorActualizacion = _sinCambio,
    Object? aviso = _sinCambio,
  }) {
    return EstadoCabinaConductor(
      rutas: rutas ?? this.rutas,
      turnos: turnos ?? this.turnos,
      conductorId: identical(conductorId, _sinCambio)
          ? this.conductorId
          : conductorId as String?,
      rutaSeleccionadaId: identical(rutaSeleccionadaId, _sinCambio)
          ? this.rutaSeleccionadaId
          : rutaSeleccionadaId as String?,
      viajeActivo: identical(viajeActivo, _sinCambio)
          ? this.viajeActivo
          : viajeActivo as ViajeBusActivo?,
      ultimaAnomaliaReportada: identical(ultimaAnomaliaReportada, _sinCambio)
          ? this.ultimaAnomaliaReportada
          : ultimaAnomaliaReportada as ReporteIncidente?,
      pulsosEnviados: pulsosEnviados ?? this.pulsosEnviados,
      anomaliasReportadas: anomaliasReportadas ?? this.anomaliasReportadas,
      viajeRecuperado: viajeRecuperado ?? this.viajeRecuperado,
      resumen: identical(resumen, _sinCambio)
          ? this.resumen
          : resumen as ResumenRuta?,
      cargando: cargando ?? this.cargando,
      procesando: procesando ?? this.procesando,
      actualizandoRuta: actualizandoRuta ?? this.actualizandoRuta,
      error: identical(error, _sinCambio) ? this.error : error as String?,
      errorActualizacion: identical(errorActualizacion, _sinCambio)
          ? this.errorActualizacion
          : errorActualizacion as String?,
      aviso: identical(aviso, _sinCambio) ? this.aviso : aviso as String?,
    );
  }
}

/// Lógica de la Cabina del Conductor de Bus (Tarea 4.4), separada de la pantalla.
///
/// Carga rutas, turnos y viaje en curso; inicia la ruta, emite telemetría GPS,
/// reporta anomalías y finaliza el recorrido usando los repositorios compartidos.
class ControladorCabinaConductor extends Notifier<EstadoCabinaConductor> {
  @override
  EstadoCabinaConductor build() {
    // La carga se agenda fuera de `build` para no modificar el estado mientras se construye.
    Future.microtask(cargarCabina);

    // Mientras la ruta está en curso, se consulta periódicamente para ver desvíos.
    final temporizador = Timer.periodic(intervaloActualizacionRuta, (_) {
      if (state.enRuta && !state.procesando && !state.actualizandoRuta) {
        actualizarRuta();
      }
    });
    ref.onDispose(temporizador.cancel);

    return const EstadoCabinaConductor();
  }

  RepositorioFlotaBus get _repositorioFlota =>
      ref.read(proveedorRepositorioFlotaBus);

  /// Carga rutas de la empresa, turnos del conductor y su viaje activo (si existe).
  Future<void> cargarCabina() async {
    if (!ref.mounted) return;
    state = state.copiarCon(cargando: true, error: null, aviso: null);

    try {
      // Sin sesión no se inventa una cédula: se envía vacía y el repositorio
      // resuelve el conductor autenticado (la ruta de la cabina ya exige sesión).
      final conductor = ref.read(proveedorSesion)?.conductorBus;
      final cedula = conductor?.cedula ?? '';
      final rutas = await _repositorioFlota.listarRutas();
      final turnos = await _repositorioFlota.obtenerTurnosConductorActual(
        cedula,
      );
      final viaje = await _repositorioFlota.obtenerViajeActivoConductor();
      if (!ref.mounted) return;
      state = state.copiarCon(
        rutas: rutas,
        turnos: turnos,
        conductorId: conductor?.conductorId,
        viajeActivo: viaje,
        viajeRecuperado: viaje != null,
      );
      // Se preselecciona la ruta en curso o la primera que el conductor puede elegir.
      final opciones = state.rutasParaElegir;
      state = state.copiarCon(
        rutaSeleccionadaId:
            viaje?.rutaId ?? (opciones.isNotEmpty ? opciones.first.id : null),
      );
    } on ExcepcionApi catch (e) {
      if (!ref.mounted) return;
      state = state.copiarCon(error: e.mensaje);
    } finally {
      if (ref.mounted) {
        state = state.copiarCon(cargando: false);
      }
    }
  }

  /// Vuelve a consultar las rutas de la empresa para reflejar desvíos activados
  /// o retirados, e indica si la ruta seleccionada cambió su desvío.
  Future<ResultadoActualizacionRuta> actualizarRuta() async {
    if (!ref.mounted || state.actualizandoRuta) {
      return ResultadoActualizacionRuta.fallida;
    }
    final desvioAnterior = state.rutaSeleccionada?.desvioActivo;
    // No limpia `error`: la consulta automática no debe borrar un aviso que el
    // conductor aún no ha leído (por ejemplo, un fallo al finalizar).
    state = state.copiarCon(actualizandoRuta: true);

    try {
      final rutas = await _repositorioFlota.listarRutas();
      if (!ref.mounted) return ResultadoActualizacionRuta.fallida;
      state = state.copiarCon(rutas: rutas, errorActualizacion: null);
      final desvioNuevo = state.rutaSeleccionada?.desvioActivo;
      // Solo cuenta como cambio si se activó, se retiró o cambió el motivo del desvío vigente.
      final motivoAntes = desvioAnterior?.activo == true
          ? desvioAnterior!.motivo
          : null;
      final motivoAhora = desvioNuevo?.activo == true
          ? desvioNuevo!.motivo
          : null;
      return motivoAntes != motivoAhora
          ? ResultadoActualizacionRuta.conCambios
          : ResultadoActualizacionRuta.sinCambios;
    } on ExcepcionApi catch (e) {
      if (ref.mounted) {
        state = state.copiarCon(errorActualizacion: e.mensaje);
      }
      return ResultadoActualizacionRuta.fallida;
    } finally {
      if (ref.mounted) {
        state = state.copiarCon(actualizandoRuta: false);
      }
    }
  }

  /// Cambia la ruta elegida en el selector.
  void seleccionarRuta(String rutaId) {
    state = state.copiarCon(rutaSeleccionadaId: rutaId);
  }

  /// Inicia la ruta seleccionada validando el turno en el momento [ahora].
  Future<void> iniciarRuta({required DateTime ahora}) async {
    final ruta = state.rutaSeleccionada;
    if (ruta == null) return;

    final puntoInicio = ruta.geometriaVigente.isNotEmpty
        ? ruta.geometriaVigente.first
        : const CoordenadaGeo(latitud: 3.4516, longitud: -76.5320);

    await _ejecutarOperacion(
      () async {
        final viaje = await _repositorioFlota.iniciarViajeConductor(
          rutaId: ruta.id,
          latitudInicial: puntoInicio.latitud,
          longitudInicial: puntoInicio.longitud,
          turnosConductor: state.turnos,
          ahora: ahora,
        );
        if (!ref.mounted) return;
        state = _sinDatosDeViaje().copiarCon(
          viajeActivo: viaje,
          pulsosEnviados: 1,
          resumen: null,
        );
      },
      alFallar: (e) async {
        if (e.codigoInterno == codigoViajeYaEnCurso) {
          await _recuperarViajeEnCurso();
        }
      },
    );
  }

  /// Trae del servidor el viaje que ya estaba en curso (por ejemplo, iniciado
  /// desde otro dispositivo) para que el conductor lo continúe.
  Future<void> _recuperarViajeEnCurso() async {
    try {
      final viaje = await _repositorioFlota.obtenerViajeActivoConductor();
      if (!ref.mounted || viaje == null) return;
      state = _sinDatosDeViaje().copiarCon(
        viajeActivo: viaje,
        viajeRecuperado: true,
        rutaSeleccionadaId: viaje.rutaId,
        resumen: null,
        error: null,
        aviso: 'Ya tenías una ruta en curso. La recuperamos para que la continúes.',
      );
    } on ExcepcionApi {
      // Se conserva el mensaje original del servidor.
    }
  }

  /// Estado sin viaje ni datos del recorrido anterior (alerta, conteos y fallos),
  /// para que nada de una ruta aparezca en la siguiente.
  EstadoCabinaConductor _sinDatosDeViaje() => state.copiarCon(
    viajeActivo: null,
    ultimaAnomaliaReportada: null,
    pulsosEnviados: 0,
    anomaliasReportadas: 0,
    viajeRecuperado: false,
    errorActualizacion: null,
  );

  /// Oculta el resumen de la última ruta finalizada.
  void cerrarResumen() => state = state.copiarCon(resumen: null);

  /// Si el servidor indica que el viaje ya no está en curso, la cabina deja de
  /// mostrarlo como activo para que el conductor pueda iniciar otro.
  Future<void> _soltarViajeSiYaNoEstaActivo(ExcepcionApi e) async {
    if (!codigosViajeNoActivo.contains(e.codigoInterno) || !ref.mounted) {
      return;
    }
    state = _sinDatosDeViaje().copiarCon(
      error: null,
      aviso: 'Esta ruta ya estaba finalizada. Puedes iniciar una nueva.',
    );
  }

  /// Envía un pulso de telemetría GPS del viaje en curso.
  ///
  /// Por ahora desplaza la posición con valores fijos de prueba; el GPS real
  /// del dispositivo queda pendiente (requiere coordinar paquetes y permisos).
  Future<void> emitirPulsoGps() async {
    final actual = state.viajeActivo;
    if (actual == null) return;

    await _ejecutarOperacion(() async {
      final viaje = await _repositorioFlota.enviarTelemetriaConductor(
        latitud: actual.latitud - 0.0022,
        longitud: actual.longitud - 0.0008,
        velocidadKmh: 31.5,
        rumboGrados: 185.0,
      );
      if (!ref.mounted) return;
      state = state.copiarCon(
        viajeActivo: viaje,
        pulsosEnviados: state.pulsosEnviados + 1,
      );
    }, alFallar: _soltarViajeSiYaNoEstaActivo);
  }

  /// Publica una anomalía del conductor. Retorna `true` si se publicó.
  Future<bool> reportarAnomalia(TipoIncidenteConductor tipo) async {
    final viaje = state.viajeActivo;
    if (viaje == null) return false;

    return _ejecutarOperacion(() async {
      final reporte = await ref
          .read(proveedorRepositorioReportesIa)
          .reportarAnomaliaConductor(
            viajeBusId: viaje.id,
            rutaId: viaje.rutaId,
            tipo: tipo,
            latitud: viaje.latitud,
            longitud: viaje.longitud,
          );
      if (!ref.mounted) return;
      state = state.copiarCon(
        ultimaAnomaliaReportada: reporte,
        anomaliasReportadas: state.anomaliasReportadas + 1,
      );
    });
  }

  /// Finaliza la ruta en curso, detiene la difusión GPS y deja el resumen del
  /// recorrido hasta el momento [ahora]. Retorna `true` si se cerró.
  Future<bool> finalizarRuta({required DateTime ahora}) {
    return _ejecutarOperacion(() async {
      await _repositorioFlota.finalizarViajeConductor();
      if (!ref.mounted) return;
      final viaje = state.viajeActivo;
      if (viaje == null) return;
      final duracion = ahora.difference(viaje.iniciadoEn);
      final resumen = ResumenRuta(
        nombreRuta: state.rutaSeleccionada?.nombre ?? 'tu ruta',
        duracion: duracion.isNegative ? Duration.zero : duracion,
        ubicacionesEnviadas: state.pulsosEnviados,
        anomaliasReportadas: state.anomaliasReportadas,
        conteoParcial: state.viajeRecuperado,
      );
      state = _sinDatosDeViaje().copiarCon(resumen: resumen);
    }, alFallar: _soltarViajeSiYaNoEstaActivo);
  }

  /// Envuelve una operación con el indicador `procesando` y el manejo de [ExcepcionApi].
  ///
  /// Ignora el pedido si ya hay otra operación en curso (evita dobles toques).
  /// [alFallar] permite reaccionar a códigos específicos del servidor.
  /// Retorna `true` si terminó sin errores.
  Future<bool> _ejecutarOperacion(
    Future<void> Function() operacion, {
    Future<void> Function(ExcepcionApi error)? alFallar,
  }) async {
    if (state.procesando) return false;
    state = state.copiarCon(procesando: true, error: null, aviso: null);
    try {
      await operacion();
      return true;
    } on ExcepcionApi catch (e) {
      if (ref.mounted) {
        state = state.copiarCon(error: e.mensaje);
        await alFallar?.call(e);
      }
      return false;
    } finally {
      if (ref.mounted) {
        state = state.copiarCon(procesando: false);
      }
    }
  }
}

/// Proveedor de la Cabina del Conductor; se reinicia cada vez que se abre la pantalla.
final proveedorCabinaConductor =
    NotifierProvider.autoDispose<
      ControladorCabinaConductor,
      EstadoCabinaConductor
    >(ControladorCabinaConductor.new);
