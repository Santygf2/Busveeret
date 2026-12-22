import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../modulos/autenticacion/presentacion/pantallas/pantalla_acceso.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_bienvenida_busveeret.dart';
import '../../modulos/conductor_bus/rutas_conductor_bus.dart';
import '../../modulos/conductor_particular/rutas_conductor_particular.dart';
import '../../modulos/empresa/rutas_empresa.dart';
import '../../modulos/pasajero/rutas_pasajero.dart';
import '../../modulos/superadmin/presentacion/pantallas/pantalla_panel_superadmin.dart';
import 'rutas_app.dart';

/// Controla si la app arranca con el video oficial `Busveeret_intro.mp4`.
/// En producción es `true`; en pruebas específicas de flujo puede sobrescribirse a `false`.
final proveedorMostrarSplash = Provider<bool>((ref) => true);

/// Enrutador principal de BusVeeret.
///
/// Ensambla las rutas transversales (bienvenida, acceso general, superadmin) y
/// delega las rutas de cada rol a su módulo independiente para evitar
/// conflictos de merge entre los 4 integrantes del equipo.
final proveedorEnrutadorApp = Provider<GoRouter>((ref) {
  final mostrarSplash = ref.watch(proveedorMostrarSplash);
  return GoRouter(
    initialLocation: mostrarSplash ? RutasApp.splash : RutasApp.acceso,
    routes: [
      GoRoute(
        path: RutasApp.inicio,
        redirect: (_, _) => mostrarSplash ? RutasApp.splash : RutasApp.acceso,
      ),
      GoRoute(
        path: RutasApp.splash,
        builder: (context, state) => const PantallaBienvenidaBusveeret(),
      ),
      GoRoute(
        path: RutasApp.acceso,
        builder: (context, state) => const PantallaAcceso(),
      ),
      ...rutasModuloPasajero(),
      ...rutasModuloConductorBus(),
      ...rutasModuloConductorParticular(),
      ...rutasModuloEmpresa(),
      GoRoute(
        path: RutasApp.panelSuperAdmin,
        builder: (context, state) => const PantallaPanelSuperAdmin(),
      ),
    ],
  );
});
