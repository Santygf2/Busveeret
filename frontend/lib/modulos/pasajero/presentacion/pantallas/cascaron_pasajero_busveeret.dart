import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/widgets/barra_navegacion_busveeret.dart';

/// Destinos principales de la barra inferior para el rol Pasajero.
const List<DestinoNavegacionBusveeret> destinosNavegacionPasajero = [
  DestinoNavegacionBusveeret(
    etiqueta: 'Buses',
    iconoInactivo: Icons.directions_bus_outlined,
    iconoActivo: Icons.directions_bus_rounded,
    tooltip: 'Buses en tiempo real',
  ),
  DestinoNavegacionBusveeret(
    etiqueta: 'Particular',
    iconoInactivo: Icons.directions_car_outlined,
    iconoActivo: Icons.directions_car_rounded,
    tooltip: 'Viajes particulares',
  ),
  DestinoNavegacionBusveeret(
    etiqueta: 'Asistente IA',
    iconoInactivo: Icons.auto_awesome_outlined,
    iconoActivo: Icons.auto_awesome_rounded,
    tooltip: 'Asistente IA de transporte',
  ),
  DestinoNavegacionBusveeret(
    etiqueta: 'Alertas',
    iconoInactivo: Icons.warning_amber_outlined,
    iconoActivo: Icons.warning_rounded,
    tooltip: 'Alertas colaborativas en ruta',
  ),
  DestinoNavegacionBusveeret(
    etiqueta: 'Perfil',
    iconoInactivo: Icons.person_outline_rounded,
    iconoActivo: Icons.person_rounded,
    tooltip: 'Perfil y alternancia de rol',
  ),
];

/// Cascarón de navegación con [BarraNavegacionBusveeret] integrado con `go_router`.
class CascaronPasajeroBusveeret extends StatelessWidget {
  const CascaronPasajeroBusveeret({
    super.key,
    required this.navegacionShell,
  });

  final StatefulNavigationShell navegacionShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: false,
      body: navegacionShell,
      bottomNavigationBar: BarraNavegacionBusveeret(
        destinos: destinosNavegacionPasajero,
        indiceActual: navegacionShell.currentIndex,
        alSeleccionar: (indice) {
          navegacionShell.goBranch(
            indice,
            initialLocation: indice == navegacionShell.currentIndex,
          );
        },
      ),
    );
  }
}
