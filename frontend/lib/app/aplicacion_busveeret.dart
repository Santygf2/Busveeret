import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../modulos/autenticacion/estado/controlador_sesion.dart';
import '../modulos/autenticacion/estado/rutas_segun_rol.dart';
import '../nucleo/proveedores_nucleo.dart';
import 'rutas/enrutador_app.dart';
import 'tema/tema_busveeret.dart';

/// Widget raíz de Busveeret con enrutamiento GoRouter y tema oficial.
class AplicacionBusveeret extends ConsumerStatefulWidget {
  const AplicacionBusveeret({super.key});

  @override
  ConsumerState<AplicacionBusveeret> createState() =>
      _AplicacionBusveeretState();
}

class _AplicacionBusveeretState extends ConsumerState<AplicacionBusveeret> {
  final _avisos = GlobalKey<ScaffoldMessengerState>();

  void _volverAEntrar() {
    final rol = ref.read(proveedorSesion.notifier).descartarVencida();
    if (rol == null) return;
    ref.read(proveedorEnrutadorApp).go(rutaAccesoDeRol(rol));
    _avisos.currentState?.showSnackBar(
      const SnackBar(content: Text('Tu sesión venció. Vuelve a entrar.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enrutador = ref.watch(proveedorEnrutadorApp);
    ref.listen(proveedorAvisoSesionVencida, (_, _) => _volverAEntrar());

    return MaterialApp.router(
      title: 'BusVeeret',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _avisos,
      theme: TemaBusveeret.claro,
      darkTheme: TemaBusveeret.cabinaOscura,
      themeMode: ThemeMode.dark,
      routerConfig: enrutador,
    );
  }
}
