import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/rutas/rutas_app.dart';
import '../autenticacion/estado/controlador_sesion.dart';
import '../autenticacion/modelos/modelos_autenticacion.dart';
import '../autenticacion/presentacion/pantallas/pantalla_acceso.dart';
import 'desarrollo/pantalla_datos_extremos_empresa.dart';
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
    builder: (context, state) =>
        const PantallaAcceso(perfilInicial: PerfilAcceso.empresa),
  ),
  GoRoute(
    path: RutasApp.registroEmpresa,
    // Sin transición de página: la bienvenida ya terminó su animación en el
    // mismo fotograma con el que empieza esta pantalla.
    pageBuilder: (context, state) => NoTransitionPage<void>(
      key: state.pageKey,
      child: const PantallaRegistroEmpresa(),
    ),
  ),
  GoRoute(
    path: RutasApp.pagoWompiEmpresa,
    redirect: _exigirSesionEmpresa,
    builder: (context, state) => const PantallaPagoWompiEmpresa(),
  ),
  GoRoute(
    path: RutasApp.panelEmpresa,
    redirect: _exigirSesionEmpresa,
    builder: (context, state) => const PantallaDashboardEmpresa(),
  ),
  // Solo en desarrollo: panel con datos extremos para pruebas visuales.
  if (kDebugMode)
    GoRoute(
      path: PantallaDatosExtremosEmpresa.ruta,
      builder: (context, state) => PantallaDatosExtremosEmpresa(
        escenario: PantallaDatosExtremosEmpresa.desdeUrl(
          state.uri.queryParameters['datos'],
        ),
      ),
    ),
];

/// Sin una sesión de administrador de empresa, el pago y el panel llevan al
/// acceso de Empresa en lugar de mostrar datos de ejemplo.
String? _exigirSesionEmpresa(BuildContext context, GoRouterState state) {
  final sesion = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(proveedorSesion);
  return sesion?.rolActivo == RolUsuario.adminEmpresa
      ? null
      : RutasApp.accesoEmpresa;
}
