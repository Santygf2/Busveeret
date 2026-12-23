import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/rutas/rutas_app.dart';
import '../autenticacion/estado/controlador_sesion.dart';
import '../autenticacion/modelos/modelos_autenticacion.dart';
import 'presentacion/pantallas/pantalla_acceso_conductor_bus.dart';
import 'presentacion/pantallas/pantalla_conductor_bus.dart';

/// Rutas exclusivas del módulo **Conductor Bus**.
///
/// Quien trabaje en el módulo Conductor Bus puede agregar o modificar subrutas
/// aquí sin tocar `enrutador_app.dart` ni las carpetas de los demás integrantes.
List<RouteBase> rutasModuloConductorBus() => [
  GoRoute(
    path: RutasApp.accesoConductorBus,
    redirect: (context, _) =>
        _hayConductorBusEnSesion(context) ? RutasApp.panelConductorBus : null,
    pageBuilder: (context, state) => CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      child: const PantallaAccesoConductorBus(),
      transitionsBuilder: (_, animacion, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animacion, curve: Curves.easeOut),
        child: child,
      ),
    ),
  ),
  GoRoute(
    path: RutasApp.panelConductorBus,
    redirect: redirigirSinSesionConductorBus,
    builder: (context, state) => const PantallaConductorBus(),
  ),
];

/// Protege la cabina: si no hay una sesión activa de Conductor de Bus (por
/// ejemplo, al recargar la página o entrar por enlace directo), envía al
/// acceso de cabina en lugar de abrirla con una identidad vacía.
String? redirigirSinSesionConductorBus(BuildContext context, GoRouterState _) {
  return _hayConductorBusEnSesion(context) ? null : RutasApp.accesoConductorBus;
}

/// `true` si hay una sesión activa con rol Conductor de Bus. Si ya la hay, el
/// acceso a cabina lleva directo a la cabina en vez de pedir los datos otra vez.
bool _hayConductorBusEnSesion(BuildContext context) {
  final sesion = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(proveedorSesion);
  return sesion?.rolActivo == RolUsuario.conductorBus &&
      sesion?.conductorBus != null;
}
