import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';

/// Datos capturados al crear una ruta habitual de bus.
typedef DatosNuevaRuta = ({
  String nombre,
  String origen,
  String destino,
  int tarifa,
  int duracion,
  bool usaParadas,
});

/// Diálogo para crear una ruta habitual con tarifa, duración y paradas.
class DialogoNuevaRuta extends StatefulWidget {
  const DialogoNuevaRuta({super.key});

  @override
  State<DialogoNuevaRuta> createState() => _DialogoNuevaRutaState();
}

class _DialogoNuevaRutaState extends State<DialogoNuevaRuta> {
  final _llave = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _origenCtrl = TextEditingController();
  final _destinoCtrl = TextEditingController();
  final _tarifaCtrl = TextEditingController(text: '2900');
  final _duracionCtrl = TextEditingController(text: '45');
  bool _usaParadas = true;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _origenCtrl.dispose();
    _destinoCtrl.dispose();
    _tarifaCtrl.dispose();
    _duracionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Crear ruta habitual'),
      content: SingleChildScrollView(
        child: Form(
          key: _llave,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CampoEntradaBusveeret(
                etiqueta: 'Nombre de la ruta',
                controlador: _nombreCtrl,
                textoSugerencia: 'Ruta T31 - Sur Norte',
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el nombre de la ruta',
                ),
              ),
              const SizedBox(height: 10),
              CampoEntradaBusveeret(
                etiqueta: 'Origen',
                controlador: _origenCtrl,
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el origen',
                ),
              ),
              const SizedBox(height: 10),
              CampoEntradaBusveeret(
                etiqueta: 'Destino',
                controlador: _destinoCtrl,
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el destino',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Tarifa COP',
                      controlador: _tarifaCtrl,
                      tipoTeclado: TextInputType.number,
                      usarCifrasTabulares: true,
                      formateadores: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Duración (min)',
                      controlador: _duracionCtrl,
                      tipoTeclado: TextInputType.number,
                      usarCifrasTabulares: true,
                      formateadores: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usar paradas oficiales'),
                value: _usaParadas,
                onChanged: (v) => setState(() => _usaParadas = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_llave.currentState?.validate() ?? false) {
              final DatosNuevaRuta datos = (
                nombre: _nombreCtrl.text.trim(),
                origen: _origenCtrl.text.trim(),
                destino: _destinoCtrl.text.trim(),
                tarifa: int.tryParse(_tarifaCtrl.text) ?? 2900,
                duracion: int.tryParse(_duracionCtrl.text) ?? 45,
                usaParadas: _usaParadas,
              );
              Navigator.of(context).pop(datos);
            }
          },
          child: const Text('Crear ruta'),
        ),
      ],
    );
  }
}
