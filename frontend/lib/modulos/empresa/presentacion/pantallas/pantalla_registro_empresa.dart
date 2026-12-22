import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../widgets/aviso_empresa.dart';
import '../widgets/cabecera_video_empresa.dart';
import '../widgets/indicador_pasos_empresa.dart';
import '../widgets/movimiento_empresa.dart';

/// Registro corporativo para Empresas de Bus en tres pasos.
///
/// Genera el `codigo_empresa` único y deja la empresa en estado
/// `pendiente_pago`, lista para el pago de la suscripción en Wompi.
class PantallaRegistroEmpresa extends ConsumerStatefulWidget {
  const PantallaRegistroEmpresa({super.key});

  @override
  ConsumerState<PantallaRegistroEmpresa> createState() =>
      _PantallaRegistroEmpresaState();
}

class _PantallaRegistroEmpresaState
    extends ConsumerState<PantallaRegistroEmpresa> {
  static const List<String> _nombresPasos = ['Empresa', 'Contacto', 'Acceso'];
  static const List<String> _descripcionesPasos = [
    'Empieza con los datos legales de tu empresa.',
    'Así te contactamos y ubicamos tu sede principal.',
    'Crea la contraseña del administrador. Con ella entras al panel de flota.',
  ];

  final _llavesPasos = List.generate(3, (_) => GlobalKey<FormState>());

  final _razonSocialCtrl = TextEditingController();
  final _nitCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController(text: '+57');
  final _direccionCtrl = TextEditingController();
  final _contrasenaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();

  int _paso = 0;
  bool _cargando = false;
  String? _error;

  // Rechazos del servidor que se muestran debajo de su propio campo.
  String? _errorNitServidor;
  String? _nitRechazado;
  String? _errorCorreoServidor;
  String? _correoRechazado;

  @override
  void dispose() {
    _razonSocialCtrl.dispose();
    _nitCtrl.dispose();
    _correoCtrl.dispose();
    _telefonoCtrl.dispose();
    _direccionCtrl.dispose();
    _contrasenaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  void _volverAlAcceso() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RutasApp.accesoEmpresa);
    }
  }

  void _irAPaso(int paso) {
    setState(() {
      _paso = paso;
      _error = null;
    });
  }

  void _continuar() {
    if (!(_llavesPasos[_paso].currentState?.validate() ?? false)) return;
    if (_paso < _nombresPasos.length - 1) {
      _irAPaso(_paso + 1);
    } else {
      _registrarEmpresa();
    }
  }

  /// Lleva al usuario al paso del campo rechazado y muestra el error en él.
  void _mostrarErrorEnPaso(int paso) {
    _irAPaso(paso);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _llavesPasos[paso].currentState?.validate();
    });
  }

  Future<void> _registrarEmpresa() async {
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      await ref
          .read(proveedorSesion.notifier)
          .registrarEmpresa(
            razonSocial: _razonSocialCtrl.text,
            nit: _nitCtrl.text,
            correoCorporativo: _correoCtrl.text,
            contrasena: _contrasenaCtrl.text,
            telefono: _telefonoCtrl.text,
            direccion: _direccionCtrl.text,
          );
      if (!mounted) return;
      context.go(RutasApp.pagoWompiEmpresa);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      switch (e.codigoInterno) {
        case 'NIT_DUPLICADO':
          _errorNitServidor = e.mensaje;
          _nitRechazado = _nitCtrl.text.trim();
          _mostrarErrorEnPaso(0);
        case 'CORREO_DUPLICADO':
          _errorCorreoServidor = e.mensaje;
          _correoRechazado = _correoCtrl.text.trim();
          _mostrarErrorEnPaso(1);
        default:
          setState(() => _error = e.mensaje);
      }
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  String? _validarNit(String? valor) {
    final base = ValidadoresFormulario.validarNit(valor);
    if (base != null) return base;
    if (_errorNitServidor != null && valor?.trim() == _nitRechazado) {
      return _errorNitServidor;
    }
    return null;
  }

  String? _validarCorreo(String? valor) {
    final base = ValidadoresFormulario.validarCorreo(valor);
    if (base != null) return base;
    if (_errorCorreoServidor != null && valor?.trim() == _correoRechazado) {
      return _errorCorreoServidor;
    }
    return null;
  }

  // Los límites de cada campo son los de `RegistrarEmpresaPeticion` en el
  // backend; el correo usa el máximo de una dirección de correo (254).
  List<Widget> _camposDelPaso(int paso) {
    switch (paso) {
      case 0:
        return [
          CampoEntradaBusveeret(
            etiqueta: 'Razón social',
            maximoCaracteres: 160,
            controlador: _razonSocialCtrl,
            textoSugerencia: 'Transportes del Valle S.A.S.',
            habilitado: !_cargando,
            validador: (v) => ValidadoresFormulario.validarTextoRequerido(
              v,
              etiqueta: 'la razón social',
            ),
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'NIT',
            maximoCaracteres: 30,
            controlador: _nitCtrl,
            textoSugerencia: '900123456-7',
            usarCifrasTabulares: true,
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            validador: _validarNit,
            alEnviar: (_) => _continuar(),
          ),
        ];
      case 1:
        return [
          CampoEntradaBusveeret(
            etiqueta: 'Correo corporativo',
            maximoCaracteres: 254,
            controlador: _correoCtrl,
            textoSugerencia: 'admin@tuempresa.co',
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: _validarCorreo,
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'Teléfono de contacto',
            maximoCaracteres: 25,
            controlador: _telefonoCtrl,
            textoSugerencia: '+573001112233',
            tipoTeclado: TextInputType.phone,
            usarCifrasTabulares: true,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarTelefono,
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'Dirección de la sede principal',
            maximoCaracteres: 200,
            controlador: _direccionCtrl,
            textoSugerencia: 'Calle 10 # 20-30, Cali',
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            validador: (v) => ValidadoresFormulario.validarTextoRequerido(
              v,
              etiqueta: 'la dirección',
              minimo: 4,
            ),
            alEnviar: (_) => _continuar(),
          ),
        ];
      default:
        return [
          CampoEntradaBusveeret(
            etiqueta: 'Contraseña administrativa',
            controlador: _contrasenaCtrl,
            textoSugerencia: 'Mínimo 8 caracteres',
            esContrasena: true,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaSegura,
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'Confirmar contraseña',
            controlador: _confirmarCtrl,
            textoSugerencia: 'Repite la contraseña',
            esContrasena: true,
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            validador: (v) =>
                ValidadoresFormulario.validarConfirmacionContrasena(
                  v,
                  _contrasenaCtrl.text,
                ),
            alEnviar: (_) => _continuar(),
          ),
          const SizedBox(height: 16),
          const AvisoEmpresa(
            texto: 'Al registrarte recibes el código de tu empresa. Tus conductores lo usan para entrar con su cédula.',
            tono: TonoAvisoEmpresa.informativo,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esUltimoPaso = _paso == _nombresPasos.length - 1;
    final duracionPaso = MovimientoEmpresa.duracion(
      context,
      MovimientoEmpresa.paso,
    );

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: CabeceraVideoEmpresa(alVolver: _volverAlAcceso),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Registra tu empresa de bus',
                        style: tema.textTheme.displaySmall,
                      ),
                      const SizedBox(height: 18),
                      IndicadorPasosEmpresa(
                        pasos: _nombresPasos,
                        pasoActual: _paso,
                      ),
                      const SizedBox(height: 20),
                      AnimatedSwitcher(
                        duration: duracionPaso,
                        switchInCurve: MovimientoEmpresa.salida,
                        switchOutCurve: MovimientoEmpresa.salida,
                        layoutBuilder: (actual, previos) => Stack(
                          alignment: Alignment.topCenter,
                          children: [...previos, ?actual],
                        ),
                        transitionBuilder: (hijo, animacion) {
                          final entrando = hijo.key == ValueKey(_paso);
                          return FadeTransition(
                            opacity: animacion,
                            child: entrando
                                ? SlideTransition(
                                    position: Tween(
                                      begin: const Offset(0.04, 0),
                                      end: Offset.zero,
                                    ).animate(animacion),
                                    child: hijo,
                                  )
                                : hijo,
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey(_paso),
                          child: Form(
                            key: _llavesPasos[_paso],
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _descripcionesPasos[_paso],
                                  style: tema.textTheme.bodyLarge?.copyWith(
                                    color: tema.textTheme.bodyMedium?.color,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                ..._camposDelPaso(_paso),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_error != null) ...[
                        AvisoEmpresa(texto: _error!),
                        const SizedBox(height: 14),
                      ],
                      PresionableEmpresa(
                        child: BotonAccionBusveeret(
                          etiqueta: esUltimoPaso
                              ? 'Registrar empresa'
                              : 'Continuar',
                          icono: esUltimoPaso
                              ? Icons.apartment_rounded
                              : Icons.arrow_forward_rounded,
                          cargando: _cargando,
                          alPresionar: _continuar,
                        ),
                      ),
                      if (_paso > 0) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _cargando
                              ? null
                              : () => _irAPaso(_paso - 1),
                          child: Text('Volver a ${_nombresPasos[_paso - 1]}'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
