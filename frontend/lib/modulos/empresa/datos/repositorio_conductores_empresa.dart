import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Gestión de conductores de bus desde el panel de la Empresa.
///
/// Se apoya en el repositorio compartido de flota para listar, crear y
/// desactivar, y añade lo que ese repositorio no ofrece: editar nombre,
/// turnos y ruta habitual, y reactivar conductores (`PUT /flota/conductores/{id}`).
abstract class RepositorioConductoresEmpresa {
  Future<List<ConductorBus>> listar();

  Future<ConductorBus> crear({
    required String cedula,
    required String nombre,
    required List<TurnoHorario> turnos,
    String? rutaHabitualId,
  });

  Future<ConductorBus> actualizar({
    required ConductorBus conductor,
    required String nombre,
    required List<TurnoHorario> turnos,
    String? rutaHabitualId,
  });

  Future<ConductorBus> desactivar(ConductorBus conductor);

  Future<ConductorBus> reactivar(ConductorBus conductor);
}

/// Implementación contra el microservicio `flota_bus_gtfs`.
class RepositorioConductoresEmpresaHttp
    implements RepositorioConductoresEmpresa {
  RepositorioConductoresEmpresaHttp({
    required this.flota,
    required this.clienteApi,
  });

  final RepositorioFlotaBus flota;
  final ClienteApi clienteApi;

  @override
  Future<List<ConductorBus>> listar() => flota.listarConductores();

  @override
  Future<ConductorBus> crear({
    required String cedula,
    required String nombre,
    required List<TurnoHorario> turnos,
    String? rutaHabitualId,
  }) {
    return flota.crearConductor(
      cedula: cedula,
      nombre: nombre,
      horariosTurno: turnos,
      rutaHabitualId: rutaHabitualId,
    );
  }

  @override
  Future<ConductorBus> actualizar({
    required ConductorBus conductor,
    required String nombre,
    required List<TurnoHorario> turnos,
    String? rutaHabitualId,
  }) async {
    final respuesta = await clienteApi.enviarPut(
      '/flota/conductores/${conductor.id}',
      cuerpo: {
        'nombre': nombre.trim(),
        'horarios_turno': turnos.map((t) => t.aJson()).toList(),
        // `null` explícito: el backend lo entiende como "sin ruta".
        'ruta_habitual_id': rutaHabitualId,
      },
    );
    return ConductorBus.desdeJson(respuesta);
  }

  @override
  Future<ConductorBus> desactivar(ConductorBus conductor) =>
      flota.desactivarConductor(conductor.id);

  @override
  Future<ConductorBus> reactivar(ConductorBus conductor) async {
    final respuesta = await clienteApi.enviarPut(
      '/flota/conductores/${conductor.id}',
      cuerpo: {'activo': true},
    );
    return ConductorBus.desdeJson(respuesta);
  }
}

/// Implementación local: guarda las ediciones encima del repositorio de flota
/// simulado, sin modificarlo.
class RepositorioConductoresEmpresaSimulado
    implements RepositorioConductoresEmpresa {
  RepositorioConductoresEmpresaSimulado({required this.flota});

  final RepositorioFlotaBus flota;
  final Map<String, ConductorBus> _ediciones = {};

  @override
  Future<List<ConductorBus>> listar() async {
    final base = await flota.listarConductores();
    return [for (final c in base) _ediciones[c.id] ?? c];
  }

  @override
  Future<ConductorBus> crear({
    required String cedula,
    required String nombre,
    required List<TurnoHorario> turnos,
    String? rutaHabitualId,
  }) {
    return flota.crearConductor(
      cedula: cedula,
      nombre: nombre,
      horariosTurno: turnos,
      rutaHabitualId: rutaHabitualId,
    );
  }

  @override
  Future<ConductorBus> actualizar({
    required ConductorBus conductor,
    required String nombre,
    required List<TurnoHorario> turnos,
    String? rutaHabitualId,
  }) async {
    final actualizado = ConductorBus(
      id: conductor.id,
      empresaId: conductor.empresaId,
      cedula: conductor.cedula,
      nombre: nombre.trim(),
      horariosTurno: List.unmodifiable(turnos),
      rutaHabitualId: rutaHabitualId,
      activo: conductor.activo,
    );
    _ediciones[conductor.id] = actualizado;
    return actualizado;
  }

  @override
  Future<ConductorBus> desactivar(ConductorBus conductor) async {
    await flota.desactivarConductor(conductor.id);
    final actualizado = _copiarActivo(conductor, activo: false);
    _ediciones[conductor.id] = actualizado;
    return actualizado;
  }

  @override
  Future<ConductorBus> reactivar(ConductorBus conductor) async {
    final actualizado = _copiarActivo(conductor, activo: true);
    _ediciones[conductor.id] = actualizado;
    return actualizado;
  }

  ConductorBus _copiarActivo(ConductorBus c, {required bool activo}) {
    return ConductorBus(
      id: c.id,
      empresaId: c.empresaId,
      cedula: c.cedula,
      nombre: c.nombre,
      horariosTurno: c.horariosTurno,
      rutaHabitualId: c.rutaHabitualId,
      activo: activo,
    );
  }
}

/// Proveedor del repositorio de conductores del panel Empresa.
final proveedorRepositorioConductoresEmpresa =
    Provider<RepositorioConductoresEmpresa>((ref) {
      final flota = ref.watch(proveedorRepositorioFlotaBus);
      if (ConfiguracionEntorno.usarModoSimulado) {
        return RepositorioConductoresEmpresaSimulado(flota: flota);
      }
      return RepositorioConductoresEmpresaHttp(
        flota: flota,
        clienteApi: ref.watch(proveedorClienteApiFlota),
      );
    });
