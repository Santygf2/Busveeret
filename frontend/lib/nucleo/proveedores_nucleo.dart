import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'almacenamiento/almacen_sesion.dart';
import 'red/cliente_api.dart';
import 'red/renovador_sesion.dart';

/// Proveedor del almacén de sesión JWT.
///
/// En memoria por defecto (modo simulado y pruebas). Con el backend real,
/// `main.dart` lo reemplaza por [AlmacenSesionSegura].
final proveedorAlmacenSesion = Provider<AlmacenSesion>((ref) {
  return AlmacenSesionMemoria();
});

/// Aviso de que la sesión venció y hay que volver a entrar. Cambia de valor en
/// cada vencimiento.
class AvisoSesionVencida extends Notifier<int> {
  @override
  int build() => 0;

  void avisar() => state++;
}

final proveedorAvisoSesionVencida = NotifierProvider<AvisoSesionVencida, int>(
  AvisoSesionVencida.new,
);

/// Renovador compartido por los clientes de los cuatro servicios.
final proveedorRenovadorSesion = Provider<RenovadorSesion>((ref) {
  final cliente = ClienteApi();
  ref.onDispose(cliente.cerrar);
  return RenovadorSesion(
    almacen: ref.watch(proveedorAlmacenSesion),
    clienteApi: cliente,
    alVencer: () => ref.read(proveedorAvisoSesionVencida.notifier).avisar(),
  );
});

/// Proveedor del cliente HTTP conectado a los contratos FastAPI de Busveeret.
final proveedorClienteApi = Provider<ClienteApi>((ref) {
  final almacen = ref.watch(proveedorAlmacenSesion);
  final cliente = ClienteApi(
    obtenerTokenAcceso: () => almacen.tokenAcceso,
    renovarSesion: ref.watch(proveedorRenovadorSesion).renovar,
  );
  ref.onDispose(cliente.cerrar);
  return cliente;
});
