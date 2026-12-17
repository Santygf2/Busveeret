import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'rutas/enrutador_app.dart';
import 'tema/tema_busveeret.dart';

/// Widget raíz de Busveeret con enrutamiento GoRouter y tema oficial.
class AplicacionBusveeret extends ConsumerWidget {
  const AplicacionBusveeret({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrutador = ref.watch(proveedorEnrutadorApp);

    return MaterialApp.router(
      title: 'Busveeret',
      debugShowCheckedModeBanner: false,
      theme: TemaBusveeret.claro,
      darkTheme: TemaBusveeret.cabinaOscura,
      themeMode: ThemeMode.light,
      routerConfig: enrutador,
    );
  }
}
