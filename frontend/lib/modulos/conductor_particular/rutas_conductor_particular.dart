import 'package:go_router/go_router.dart';

import '../../app/rutas/rutas_app.dart';
import '../autenticacion/presentacion/pantallas/pantalla_panel_usuario.dart';
import 'presentacion/pantallas/pantalla_certificados_particular.dart';
import 'presentacion/pantallas/pantalla_conductor_particular.dart';
import 'presentacion/pantallas/pantalla_registro_conductor_particular.dart';

/// Rutas exclusivas del módulo **Conductor Particular**.
///
/// Quien trabaje en el módulo Conductor Particular puede agregar o modificar
/// subrutas aquí sin tocar `enrutador_app.dart` ni las carpetas de los demás integrantes.
List<RouteBase> rutasModuloConductorParticular() => [
      GoRoute(
        path: RutasApp.registroConductorParticular,
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const PantallaRegistroConductorParticular(),
        ),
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
    ];
