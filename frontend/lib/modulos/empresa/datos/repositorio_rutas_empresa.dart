import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../nucleo/red/cliente_api.dart';
import '../../flota_bus/datos/repositorio_flota_bus.dart';
import '../../flota_bus/modelos/modelos_flota_bus.dart';

/// Datos editables de una ruta habitual de bus.
typedef DatosRuta = ({
  String nombre,
  String origen,
  String destino,
  int tarifaCop,
  int duracionEstimadaMin,
  bool usaParadas,
  List<CoordenadaGeo> trazado,
  List<ParadaBus> paradas,
});

/// Gestión de rutas desde el panel de la Empresa.
///
/// Se apoya en el repositorio compartido de flota para listar, crear y
/// configurar desvíos, y añade la edición de rutas (`PUT /flota/rutas/{id}`),
/// que ese repositorio no ofrece.
abstract class RepositorioRutasEmpresa {
  /// Si publicar un desvío exige haber dibujado el recorrido alterno.
  ///
  /// El backend lo rechaza sin él. La flota de demostración inventa uno.
  bool get exigeRecorridoAlterno;

  Future<List<RutaBus>> listar();

  Future<RutaBus> crear(DatosRuta datos);

  Future<RutaBus> actualizar(RutaBus ruta, DatosRuta datos);

  Future<RutaBus> configurarDesvio(
    RutaBus ruta, {
    required bool activo,
    String motivo = '',
    List<CoordenadaGeo>? recorridoAlterno,
    List<ParadaBus> paradasAlternas = const [],
  });
}

/// Implementación contra el microservicio `flota_bus_gtfs`.
class RepositorioRutasEmpresaHttp implements RepositorioRutasEmpresa {
  RepositorioRutasEmpresaHttp({required this.flota, required this.clienteApi});

  final RepositorioFlotaBus flota;
  final ClienteApi clienteApi;

  @override
  bool get exigeRecorridoAlterno => true;

  @override
  Future<List<RutaBus>> listar() => flota.listarRutas();

  @override
  Future<RutaBus> crear(DatosRuta datos) {
    return flota.crearRuta(
      nombre: datos.nombre,
      origen: datos.origen,
      destino: datos.destino,
      tarifaCop: datos.tarifaCop,
      duracionEstimadaMin: datos.duracionEstimadaMin,
      usaParadas: datos.usaParadas,
      geometria: datos.trazado,
      paradas: datos.usaParadas ? datos.paradas : const [],
    );
  }

  @override
  Future<RutaBus> actualizar(RutaBus ruta, DatosRuta datos) async {
    final respuesta = await clienteApi.enviarPut(
      '/flota/rutas/${ruta.id}',
      cuerpo: {
        'nombre': datos.nombre.trim(),
        'origen': datos.origen.trim(),
        'destino': datos.destino.trim(),
        'tarifa_cop': datos.tarifaCop,
        'duracion_estimada_min': datos.duracionEstimadaMin,
        'usa_paradas': datos.usaParadas,
        'geometria': CoordenadaGeo.listaAGeoJsonLineString(datos.trazado),
        'paradas': datos.usaParadas
            ? datos.paradas.map((p) => p.aJson()).toList()
            : const <Map<String, dynamic>>[],
      },
    );
    return RutaBus.desdeJson(respuesta);
  }

  @override
  Future<RutaBus> configurarDesvio(
    RutaBus ruta, {
    required bool activo,
    String motivo = '',
    List<CoordenadaGeo>? recorridoAlterno,
    List<ParadaBus> paradasAlternas = const [],
  }) {
    return flota.configurarDesvio(
      rutaId: ruta.id,
      activo: activo,
      motivo: motivo,
      geometriaAlterna: recorridoAlterno,
      paradasAlternas: paradasAlternas,
    );
  }
}

/// Implementación local: guarda las ediciones encima del repositorio de flota
/// simulado, sin modificarlo. El desvío sigue viniendo del repositorio base.
class RepositorioRutasEmpresaSimulado implements RepositorioRutasEmpresa {
  RepositorioRutasEmpresaSimulado({required this.flota});

  final RepositorioFlotaBus flota;
  final Map<String, DatosRuta> _ediciones = {};

  @override
  bool get exigeRecorridoAlterno => false;

  @override
  Future<List<RutaBus>> listar() async {
    final base = await flota.listarRutas();
    return [for (final r in base) _combinar(r)];
  }

  @override
  Future<RutaBus> crear(DatosRuta datos) {
    return flota.crearRuta(
      nombre: datos.nombre,
      origen: datos.origen,
      destino: datos.destino,
      tarifaCop: datos.tarifaCop,
      duracionEstimadaMin: datos.duracionEstimadaMin,
      usaParadas: datos.usaParadas,
      geometria: datos.trazado,
      paradas: datos.usaParadas ? datos.paradas : const [],
    );
  }

  @override
  Future<RutaBus> actualizar(RutaBus ruta, DatosRuta datos) async {
    _ediciones[ruta.id] = datos;
    return _combinar(ruta);
  }

  @override
  Future<RutaBus> configurarDesvio(
    RutaBus ruta, {
    required bool activo,
    String motivo = '',
    List<CoordenadaGeo>? recorridoAlterno,
    List<ParadaBus> paradasAlternas = const [],
  }) async {
    final base = await flota.configurarDesvio(
      rutaId: ruta.id,
      activo: activo,
      motivo: motivo,
      geometriaAlterna: recorridoAlterno,
      paradasAlternas: paradasAlternas,
    );
    return _combinar(base);
  }

  RutaBus _combinar(RutaBus base) {
    final datos = _ediciones[base.id];
    if (datos == null) return base;
    return RutaBus(
      id: base.id,
      empresaId: base.empresaId,
      nombre: datos.nombre.trim(),
      origen: datos.origen.trim(),
      destino: datos.destino.trim(),
      tarifaCop: datos.tarifaCop,
      geometria: datos.trazado,
      geometriaVigente: base.tieneDesvioActivo
          ? base.geometriaVigente
          : datos.trazado,
      duracionEstimadaMin: datos.duracionEstimadaMin,
      usaParadas: datos.usaParadas,
      paradas: datos.usaParadas ? datos.paradas : const [],
      desvioActivo: base.desvioActivo,
      conductoresAsignados: base.conductoresAsignados,
      activa: base.activa,
    );
  }
}

/// Proveedor del repositorio de rutas del panel Empresa.
final proveedorRepositorioRutasEmpresa = Provider<RepositorioRutasEmpresa>((
  ref,
) {
  final flota = ref.watch(proveedorRepositorioFlotaBus);
  if (ConfiguracionEntorno.usarModoSimulado) {
    return RepositorioRutasEmpresaSimulado(flota: flota);
  }
  return RepositorioRutasEmpresaHttp(
    flota: flota,
    clienteApi: ref.watch(proveedorClienteApiFlota),
  );
});
