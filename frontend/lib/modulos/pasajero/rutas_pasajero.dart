import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/rutas/rutas_app.dart';
import '../autenticacion/presentacion/pantallas/pantalla_panel_usuario.dart';
import 'presentacion/pantallas/cascaron_pasajero_busveeret.dart';
import 'presentacion/pantallas/pantalla_alertas_waze.dart';
import 'presentacion/pantallas/pantalla_chat_ia.dart';
import 'presentacion/pantallas/pantalla_pasajero_bus.dart';
import 'presentacion/pantallas/pantalla_pasajero_particular.dart';
import 'presentacion/pantallas/pantalla_registro_mascota.dart';
import 'presentacion/pantallas/pantalla_registro_pasajero.dart';

/// Rutas exclusivas del módulo **Pasajero**.
///
/// Quien trabaje en el módulo Pasajero puede agregar o modificar subrutas aquí
/// sin tocar `enrutador_app.dart` ni las carpetas de los demás integrantes.
List<RouteBase> rutasModuloPasajero() => [
      GoRoute(
        path: RutasApp.registroPasajero,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 220),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          child: const PantallaRegistroPasajero(),
          transitionsBuilder: (_, animacion, _, child) => FadeTransition(
            opacity: CurvedAnimation(
              parent: animacion,
              curve: Curves.easeOut,
            ),
            child: child,
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navegacionShell) => CascaronPasajeroBusveeret(
          navegacionShell: navegacionShell,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.pasajeroBuses,
                builder: (context, state) => const PantallaPasajeroBus(
                  mostrarAppBar: false,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.pasajeroParticular,
                builder: (context, state) => const PantallaPasajeroParticular(
                  mostrarAppBar: false,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.chatIaTransporte,
                builder: (context, state) => const PantallaChatIaTransporte(
                  mostrarAppBar: false,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.pasajeroAlertas,
                builder: (context, state) => const PantallaAlertasWaze(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.panelPasajero,
                builder: (context, state) => const PantallaPanelUsuario(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RutasApp.registroMascota,
        builder: (context, state) => const PantallaRegistroMascota(),
      ),
    ];
