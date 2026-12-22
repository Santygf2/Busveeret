import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/widgets/barra_navegacion_busveeret.dart';

/// Destinos principales de la barra inferior futurista para el rol Pasajero:
/// **Transporte**, **Social**, **Ofertas** y **Perfil**.
const List<DestinoNavegacionBusveeret> destinosNavegacionPasajero = [
  DestinoNavegacionBusveeret(
    etiqueta: 'Transporte',
    iconoInactivo: Icons.commute_outlined,
    iconoActivo: Icons.commute_rounded,
    tooltip: 'Buses y viajes particulares',
  ),
  DestinoNavegacionBusveeret(
    etiqueta: 'Social',
    iconoInactivo: Icons.play_circle_outline_rounded,
    iconoActivo: Icons.play_circle_rounded,
    tooltip: 'Videos cortos y comunidad BusVeeret',
  ),
  DestinoNavegacionBusveeret(
    etiqueta: 'Ofertas',
    iconoInactivo: Icons.work_outline_rounded,
    iconoActivo: Icons.work_rounded,
    tooltip: 'Vacantes y oportunidades de empleo',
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
      backgroundColor: const Color(0xFF040B16),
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
