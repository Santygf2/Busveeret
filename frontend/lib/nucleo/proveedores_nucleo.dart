import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'almacenamiento/almacen_sesion.dart';
import 'red/cliente_api.dart';

/// Proveedor del almacén de sesión JWT en memoria.
final proveedorAlmacenSesion = Provider<AlmacenSesion>((ref) {
  return AlmacenSesionMemoria();
});

/// Proveedor del cliente HTTP conectado a los contratos FastAPI de Busveeret.
final proveedorClienteApi = Provider<ClienteApi>((ref) {
  final almacen = ref.watch(proveedorAlmacenSesion);
  final cliente = ClienteApi(
    obtenerTokenAcceso: () => almacen.tokenAcceso,
  );
  ref.onDispose(cliente.cerrar);
  return cliente;
});
