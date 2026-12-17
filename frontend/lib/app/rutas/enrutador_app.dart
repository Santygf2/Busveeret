import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../modulos/autenticacion/presentacion/pantallas/pantalla_acceso.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_certificados_particular.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_panel_usuario.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_registro_empresa.dart';
import '../../modulos/autenticacion/presentacion/pantallas/pantalla_sesion_destino.dart';
import '../../modulos/empresas/presentacion/pantallas/pantalla_pago_wompi_empresa.dart';
import '../../modulos/superadmin/presentacion/pantallas/pantalla_panel_superadmin.dart';
import 'rutas_app.dart';

/// Enrutador principal de Busveeret.
final proveedorEnrutadorApp = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: RutasApp.acceso,
    routes: [
      GoRoute(
        path: RutasApp.inicio,
        redirect: (_, _) => RutasApp.acceso,
      ),
      GoRoute(
        path: RutasApp.acceso,
        builder: (context, state) => const PantallaAcceso(),
      ),
      GoRoute(
        path: RutasApp.accesoConductorBus,
        builder: (context, state) => const PantallaAcceso(
          perfilInicial: PerfilAcceso.conductorBus,
        ),
      ),
      GoRoute(
        path: RutasApp.registroEmpresa,
        builder: (context, state) => const PantallaRegistroEmpresa(),
      ),
      GoRoute(
        path: RutasApp.panelPasajero,
        builder: (context, state) => const PantallaPanelUsuario(),
      ),
      GoRoute(
        path: RutasApp.panelConductorParticular,
        builder: (context, state) => const PantallaPanelUsuario(),
      ),
      GoRoute(
        path: RutasApp.certificadosParticular,
        builder: (context, state) => const PantallaCertificadosParticular(),
      ),
      GoRoute(
        path: RutasApp.panelConductorBus,
        builder: (context, state) => const PantallaSesionDestino(
          tituloPanel: 'Turno de conductor de bus',
          descripcionPanel:
              'Acceso de cabina validado con cédula y código único de empresa.',
          usarCabinaOscura: true,
        ),
      ),
      GoRoute(
        path: RutasApp.pagoWompiEmpresa,
        builder: (context, state) => const PantallaPagoWompiEmpresa(),
      ),
      GoRoute(
        path: RutasApp.panelEmpresa,
        builder: (context, state) => const PantallaSesionDestino(
          tituloPanel: 'Panel administrativo de empresa',
          descripcionPanel:
              'Suscripción activa verificada. Lista para gestión de flota y conductores.',
        ),
      ),
      GoRoute(
        path: RutasApp.panelSuperAdmin,
        builder: (context, state) => const PantallaPanelSuperAdmin(),
      ),
    ],
  );
});
