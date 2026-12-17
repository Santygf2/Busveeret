import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tema/tipografia_busveeret.dart';

/// Campo de texto con etiqueta superior en tipo oración, alineado a la izquierda
/// y opción de cifras tabulares para cédula, NIT, código de empresa y OTP.
class CampoEntradaBusveeret extends StatefulWidget {
  const CampoEntradaBusveeret({
    super.key,
    required this.etiqueta,
    required this.controlador,
    this.textoSugerencia,
    this.textoAyuda,
    this.validador,
    this.tipoTeclado = TextInputType.text,
    this.accionTeclado = TextInputAction.next,
    this.esContrasena = false,
    this.usarCifrasTabulares = false,
    this.habilitado = true,
    this.maximoLineas = 1,
    this.maximoCaracteres,
    this.formateadores,
    this.alCambiar,
    this.alEnviar,
    this.prefijoTexto,
  });

  final String etiqueta;
  final TextEditingController controlador;
  final String? textoSugerencia;
  final String? textoAyuda;
  final FormFieldValidator<String>? validador;
  final TextInputType tipoTeclado;
  final TextInputAction accionTeclado;
  final bool esContrasena;
  final bool usarCifrasTabulares;
  final bool habilitado;
  final int maximoLineas;
  final int? maximoCaracteres;
  final List<TextInputFormatter>? formateadores;
  final ValueChanged<String>? alCambiar;
  final ValueChanged<String>? alEnviar;
  final String? prefijoTexto;

  @override
  State<CampoEntradaBusveeret> createState() => _CampoEntradaBusveeretState();
}

class _CampoEntradaBusveeretState extends State<CampoEntradaBusveeret> {
  bool _ocultarTexto = true;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colorTexto = tema.colorScheme.onSurface;

    final estiloEntrada = widget.usarCifrasTabulares
        ? TipografiaBusveeret.credencialTabular(color: colorTexto, tamano: 20)
        : tema.textTheme.bodyLarge;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.etiqueta,
          style: tema.textTheme.labelLarge?.copyWith(fontSize: 14),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: widget.controlador,
          validator: widget.validador,
          keyboardType: widget.tipoTeclado,
          textInputAction: widget.accionTeclado,
          obscureText: widget.esContrasena && _ocultarTexto,
          enabled: widget.habilitado,
          maxLines: widget.esContrasena ? 1 : widget.maximoLineas,
          maxLength: widget.maximoCaracteres,
          inputFormatters: widget.formateadores,
          onChanged: widget.alCambiar,
          onFieldSubmitted: widget.alEnviar,
          style: estiloEntrada,
          decoration: InputDecoration(
            hintText: widget.textoSugerencia,
            helperText: widget.textoAyuda,
            counterText: '',
            prefixText: widget.prefijoTexto,
            suffixIcon: widget.esContrasena
                ? IconButton(
                    tooltip: _ocultarTexto ? 'Mostrar contraseña' : 'Ocultar contraseña',
                    onPressed: () => setState(() => _ocultarTexto = !_ocultarTexto),
                    icon: Icon(
                      _ocultarTexto ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
