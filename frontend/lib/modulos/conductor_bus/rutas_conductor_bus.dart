import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 220),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          child: const PantallaAccesoConductorBus(),
          transitionsBuilder: (_, animacion, _, child) => FadeTransition(
            opacity: CurvedAnimation(
              parent: animacion,
              curve: Curves.easeOut,
            ),
            child: child,
          ),
        ),
      ),
      GoRoute(
        path: RutasApp.panelConductorBus,
        builder: (context, state) => const PantallaConductorBus(),
      ),
    ];
