import 'package:go_router/go_router.dart';

import '../../app/rutas/rutas_app.dart';
import 'presentacion/pantallas/pantalla_acceso_conductor_bus.dart';
import 'presentacion/pantallas/pantalla_conductor_bus.dart';

/// Rutas exclusivas del módulo **Conductor Bus**.
///
/// Quien trabaje en el módulo Conductor Bus puede agregar o modificar subrutas
/// aquí sin tocar `enrutador_app.dart` ni las carpetas de los demás integrantes.
List<RouteBase> rutasModuloConductorBus() => [
      GoRoute(
        path: RutasApp.accesoConductorBus,
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const PantallaAccesoConductorBus(),
        ),
      ),
      GoRoute(
        path: RutasApp.panelConductorBus,
        builder: (context, state) => const PantallaConductorBus(),
      ),
    ];
