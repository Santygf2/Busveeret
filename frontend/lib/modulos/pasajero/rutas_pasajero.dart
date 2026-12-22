import 'package:go_router/go_router.dart';

import '../../app/rutas/rutas_app.dart';
import '../autenticacion/presentacion/pantallas/pantalla_panel_usuario.dart';
import 'presentacion/pantallas/cascaron_pasajero_busveeret.dart';
import 'presentacion/pantallas/pantalla_alertas_waze.dart';
import 'presentacion/pantallas/pantalla_chat_ia.dart';
import 'presentacion/pantallas/pantalla_ofertas_pasajero.dart';
import 'presentacion/pantallas/pantalla_pasajero_bus.dart';
import 'presentacion/pantallas/pantalla_pasajero_particular.dart';
import 'presentacion/pantallas/pantalla_registro_mascota.dart';
import 'presentacion/pantallas/pantalla_registro_pasajero.dart';
import 'presentacion/pantallas/pantalla_social_pasajero.dart';
import 'presentacion/pantallas/pantalla_transporte_pasajero.dart';

/// Rutas exclusivas del módulo **Pasajero**.
///
/// Organiza el cascarón inferior futurista en 4 apartados principales:
/// 0) **Transporte** (Bus y Particular + Asistente IA y Alertas)
/// 1) **Social** (feed vertical estilo reels)
/// 2) **Ofertas** (vacantes laborales estilo Computrabajo)
/// 3) **Perfil** (panel de usuario, alternancia de rol y mascotas)
List<RouteBase> rutasModuloPasajero() => [
      GoRoute(
        path: RutasApp.registroPasajero,
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const PantallaRegistroPasajero(),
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
                path: RutasApp.pasajeroTransporte,
                builder: (context, state) => const PantallaTransportePasajero(),
              ),
              GoRoute(
                path: RutasApp.pasajeroBuses,
                builder: (context, state) => const PantallaPasajeroBus(
                  mostrarAppBar: true,
                ),
              ),
              GoRoute(
                path: RutasApp.pasajeroParticular,
                builder: (context, state) => const PantallaPasajeroParticular(
                  mostrarAppBar: true,
                ),
              ),
              GoRoute(
                path: RutasApp.chatIaTransporte,
                builder: (context, state) => const PantallaChatIaTransporte(
                  mostrarAppBar: true,
                ),
              ),
              GoRoute(
                path: RutasApp.pasajeroAlertas,
                builder: (context, state) => const PantallaAlertasWaze(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.pasajeroSocial,
                builder: (context, state) => const PantallaSocialPasajero(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RutasApp.pasajeroOfertas,
                builder: (context, state) => const PantallaOfertasPasajero(),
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
