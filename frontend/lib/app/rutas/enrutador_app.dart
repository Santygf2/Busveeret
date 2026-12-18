import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../modulos/autenticacion/presentacion/pantallas/cascaron_pasajero_busveeret.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_acceso.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_acceso_conductor_bus.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_bienvenida_busveeret.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_certificados_particular.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_panel_usuario.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_registro_empresa.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_registro_pasajero.dart';
import '../../modulos/empresas/presentacion/pantallas/pantalla_pago_wompi_empresa.dart';
import '../../modulos/flota_bus/presentacion/pantallas/pantalla_conductor_bus.dart';
import '../../modulos/flota_bus/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import '../../modulos/flota_bus/presentacion/pantallas/pantalla_pasajero_bus.dart';
import '../../modulos/particulares/presentacion/pantallas/pantalla_conductor_particular.dart';
import '../../modulos/particulares/presentacion/pantallas/pantalla_pasajero_particular.dart';
import '../../modulos/particulares/presentacion/pantallas/pantalla_registro_mascota.dart';
import '../../modulos/reportes_ia/presentacion/pantallas/pantalla_alertas_waze.dart';
import '../../modulos/reportes_ia/presentacion/pantallas/pantalla_chat_ia.dart';
import '../../modulos/superadmin/presentacion/pantallas/pantalla_panel_superadmin.dart';
import 'rutas_app.dart';

/// Controla si la app arranca con el video oficial `bus_intro.mp4`.
/// En producción es `true`; en pruebas específicas de flujo puede sobrescribirse a `false`.
final proveedorMostrarSplash = Provider<bool>((ref) => true);

/// Enrutador principal de BusVeeret.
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
        path: RutasApp.accesoEmpresa,
        builder: (context, state) => const PantallaAcceso(
          perfilInicial: PerfilAcceso.empresa,
        ),
      ),
      GoRoute(
        path: RutasApp.registroEmpresa,
        builder: (context, state) => const PantallaRegistroEmpresa(),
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
      GoRoute(
        path: RutasApp.panelConductorParticular,
        builder: (context, state) => const PantallaPanelUsuario(),
      ),
      GoRoute(
        path: RutasApp.gestionConductorParticular,
        builder: (context, state) => const PantallaConductorParticular(),
      ),
      GoRoute(
        path: RutasApp.certificadosParticular,
        builder: (context, state) => const PantallaCertificadosParticular(),
      ),
      GoRoute(
        path: RutasApp.panelConductorBus,
        builder: (context, state) => const PantallaConductorBus(),
      ),
      GoRoute(
        path: RutasApp.pagoWompiEmpresa,
        builder: (context, state) => const PantallaPagoWompiEmpresa(),
      ),
      GoRoute(
        path: RutasApp.panelEmpresa,
        builder: (context, state) => const PantallaDashboardEmpresa(),
      ),
      GoRoute(
        path: RutasApp.panelSuperAdmin,
        builder: (context, state) => const PantallaPanelSuperAdmin(),
      ),
    ],
  );
});
