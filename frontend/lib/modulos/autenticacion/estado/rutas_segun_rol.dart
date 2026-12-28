import '../../../app/rutas/rutas_app.dart';
import '../modelos/modelos_autenticacion.dart';

/// Pantalla a la que entra cada rol con la sesión abierta.
String rutaInicialDeSesion(SesionActiva sesion) => switch (sesion.rolActivo) {
  RolUsuario.pasajero => RutasApp.panelPasajero,
  RolUsuario.conductorParticular => RutasApp.panelConductorParticular,
  RolUsuario.conductorBus => RutasApp.panelConductorBus,
  RolUsuario.adminEmpresa =>
    sesion.empresa?.estadoSuscripcion == EstadoSuscripcionEmpresa.pendientePago
        ? RutasApp.pagoWompiEmpresa
        : RutasApp.panelEmpresa,
  RolUsuario.superadmin => RutasApp.panelSuperAdmin,
};

/// Pantalla de acceso de cada rol, para cuando la sesión vence.
String rutaAccesoDeRol(RolUsuario rol) => switch (rol) {
  RolUsuario.conductorBus => RutasApp.accesoConductorBus,
  RolUsuario.adminEmpresa => RutasApp.accesoEmpresa,
  RolUsuario.pasajero ||
  RolUsuario.conductorParticular ||
  RolUsuario.superadmin => RutasApp.acceso,
};
