import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';

/// Datos capturados al registrar un conductor de bus.
typedef DatosNuevoConductor = ({
  String cedula,
  String nombre,
  String inicio,
  String fin,
});

/// Diálogo para registrar un conductor de bus con su turno.
class DialogoNuevoConductor extends StatefulWidget {
  const DialogoNuevoConductor({super.key});

  @override
  State<DialogoNuevoConductor> createState() => _DialogoNuevoConductorState();
}

class _DialogoNuevoConductorState extends State<DialogoNuevoConductor> {
  final _llave = GlobalKey<FormState>();
  final _cedulaCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _inicioCtrl = TextEditingController(text: '06:00');
  final _finCtrl = TextEditingController(text: '14:00');

  @override
  void dispose() {
    _cedulaCtrl.dispose();
    _nombreCtrl.dispose();
    _inicioCtrl.dispose();
    _finCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar conductor de bus'),
      content: SingleChildScrollView(
        child: Form(
          key: _llave,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CampoEntradaBusveeret(
                etiqueta: 'Cédula',
                controlador: _cedulaCtrl,
                tipoTeclado: TextInputType.number,
                usarCifrasTabulares: true,
                formateadores: [FilteringTextInputFormatter.digitsOnly],
                validador: ValidadoresFormulario.validarCedula,
              ),
              const SizedBox(height: 12),
              CampoEntradaBusveeret(
                etiqueta: 'Nombre completo',
                controlador: _nombreCtrl,
                validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                  v,
                  etiqueta: 'el nombre del conductor',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Inicio turno',
                      controlador: _inicioCtrl,
                      usarCifrasTabulares: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CampoEntradaBusveeret(
                      etiqueta: 'Fin turno',
                      controlador: _finCtrl,
                      usarCifrasTabulares: true,
                    ),
                  ),
                ],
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
              final DatosNuevoConductor datos = (
                cedula: _cedulaCtrl.text.trim(),
                nombre: _nombreCtrl.text.trim(),
                inicio: _inicioCtrl.text.trim(),
                fin: _finCtrl.text.trim(),
              );
              Navigator.of(context).pop(datos);
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
