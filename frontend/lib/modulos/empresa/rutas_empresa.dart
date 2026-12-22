import 'package:go_router/go_router.dart';

import '../../app/rutas/rutas_app.dart';
import '../autenticacion/presentacion/pantallas/pantalla_acceso.dart';
import 'presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'presentacion/pantallas/pantalla_pago_wompi_empresa.dart';
import 'presentacion/pantallas/pantalla_registro_empresa.dart';

/// Rutas exclusivas del módulo **Empresa**.
///
/// Quien trabaje en el módulo Empresa puede agregar o modificar subrutas aquí
/// sin tocar `enrutador_app.dart` ni las carpetas de los demás integrantes.
List<RouteBase> rutasModuloEmpresa() => [
      GoRoute(
        path: RutasApp.accesoEmpresa,
        builder: (context, state) => const PantallaAcceso(
          perfilInicial: PerfilAcceso.empresa,
        ),
      ),
      GoRoute(
        path: RutasApp.registroEmpresa,
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const PantallaRegistroEmpresa(),
        ),
      ),
      GoRoute(
        path: RutasApp.pagoWompiEmpresa,
        builder: (context, state) => const PantallaPagoWompiEmpresa(),
      ),
      GoRoute(
        path: RutasApp.panelEmpresa,
        builder: (context, state) => const PantallaDashboardEmpresa(),
      ),
    ];
