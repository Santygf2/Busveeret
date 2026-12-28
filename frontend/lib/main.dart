import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/aplicacion_busveeret.dart';
import 'nucleo/almacenamiento/almacen_sesion.dart';
import 'nucleo/configuracion/configuracion_entorno.dart';
import 'nucleo/proveedores_nucleo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Los datos simulados se reinician con la app, así que solo la sesión del
  // backend real se guarda en el dispositivo.
  AlmacenSesionSegura? almacen;
  if (!ConfiguracionEntorno.usarModoSimulado) {
    almacen = AlmacenSesionSegura();
    await almacen.cargar();
  }
  runApp(
    ProviderScope(
      overrides: [
        if (almacen != null)
          proveedorAlmacenSesion.overrideWithValue(almacen),
      ],
      child: const AplicacionBusveeret(),
    ),
  );
}
