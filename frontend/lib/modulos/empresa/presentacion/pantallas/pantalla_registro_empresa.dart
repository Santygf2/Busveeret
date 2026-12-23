import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../autenticacion/modelos/modelos_autenticacion.dart';
import '../../datos/repositorio_empresas.dart';
import '../../dominio/mensajes_error_empresa.dart';
import '../widgets/indicador_pasos_empresa.dart';
import '../widgets/movimiento_empresa.dart';

/// Registro y acceso corporativo para **Empresa**.
///
/// Empieza en el último fotograma de la transición de bienvenida
/// (`transicion_empresa/frame_47.webp`), así que no hay corte entre las dos
/// pantallas. Abajo aparece un panel translúcido que cambia en sitio entre:
///
/// * **Registrar empresa**, en tres pasos (empresa, contacto y acceso). Genera
///   el `codigo_empresa` único y deja la empresa en `pendiente_pago`, lista
///   para pagar la suscripción en Wompi.
/// * **Iniciar sesión**, con correo, contraseña y código OTP corporativo.
class PantallaRegistroEmpresa extends ConsumerStatefulWidget {
  const PantallaRegistroEmpresa({super.key});

  /// Fotograma con el que termina la transición de Empresa en la bienvenida.
  static const String fotogramaFondo =
      'assets/imagenes/transicion_empresa/frame_47.webp';

  @override
  ConsumerState<PantallaRegistroEmpresa> createState() =>
      _PantallaRegistroEmpresaState();
}

class _PantallaRegistroEmpresaState
    extends ConsumerState<PantallaRegistroEmpresa>
    with SingleTickerProviderStateMixin {
  static const List<String> _nombresPasos = ['Empresa', 'Contacto', 'Acceso'];
  static const List<String> _descripcionesPasos = [
    'Empieza con los datos legales de tu empresa.',
    'Así te contactamos y ubicamos tu sede principal.',
    'Crea la contraseña del administrador. Con ella entras al panel de flota.',
  ];

  final _llavesPasos = List.generate(3, (_) => GlobalKey<FormState>());
  final _llaveFormularioLogin = GlobalKey<FormState>();

  final _razonSocialCtrl = TextEditingController();
  final _nitCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController(text: '+57');
  final _direccionCtrl = TextEditingController();
  final _contrasenaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();
  final _otpLoginCtrl = TextEditingController();

  late final AnimationController _controladorEntrada;
  late final Animation<double> _opacidadVelo;
  late final Animation<double> _opacidadPanel;
  late final Animation<Offset> _desplazamientoPanel;
  bool _entradaIniciada = false;

  int _paso = 0;
  bool _modoIniciarSesion = false;
  bool _ocultarContrasena = true;
  bool _cargando = false;
  bool _enviandoOtp = false;
  String? _error;
  String? _confirmacionOtp;

  // Rechazos del servidor que se muestran debajo de su propio campo.
  String? _errorNitServidor;
  String? _nitRechazado;
  String? _errorCorreoServidor;
  String? _correoRechazado;

  @override
  void initState() {
    super.initState();
    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _opacidadVelo = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0, 0.45, curve: Curves.easeOut),
    );
    _opacidadPanel = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.12, 0.7, curve: MovimientoEmpresa.salida),
    );
    _desplazamientoPanel = Tween(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controladorEntrada,
            curve: const Interval(0.12, 0.8, curve: MovimientoEmpresa.salida),
          ),
        );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entradaIniciada) return;
    _entradaIniciada = true;
    // Con movimiento reducido el panel aparece ya colocado.
    if (MovimientoEmpresa.reducido(context)) {
      _controladorEntrada.value = 1;
    } else {
      _controladorEntrada.forward();
    }
  }

  @override
  void dispose() {
    _controladorEntrada.dispose();
    _razonSocialCtrl.dispose();
    _nitCtrl.dispose();
    _correoCtrl.dispose();
    _telefonoCtrl.dispose();
    _direccionCtrl.dispose();
    _contrasenaCtrl.dispose();
    _confirmarCtrl.dispose();
    _otpLoginCtrl.dispose();
    super.dispose();
  }

  /// Botón en pantalla y botón atrás del teléfono: retroceden un paso sin
  /// perder lo escrito, en vez de cerrar la app.
  void _manejarVolver() {
    if (_cargando) return;
    HapticFeedback.selectionClick();
    if (_modoIniciarSesion) {
      _alternarModoAcceso();
      return;
    }
    if (_paso > 0) {
      _irAPaso(_paso - 1);
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RutasApp.splash);
    }
  }

  void _alternarModoAcceso() {
    HapticFeedback.selectionClick();
    setState(() {
      _modoIniciarSesion = !_modoIniciarSesion;
      _error = null;
      _confirmacionOtp = null;
    });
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
          _errorNitServidor = e.mensajeClaro;
          _nitRechazado = _nitCtrl.text.trim();
          _mostrarErrorEnPaso(0);
        case 'CORREO_DUPLICADO':
          _errorCorreoServidor = e.mensajeClaro;
          _correoRechazado = _correoCtrl.text.trim();
          _mostrarErrorEnPaso(1);
        default:
          setState(() => _error = e.mensajeClaro);
      }
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _solicitarOtpEmpresa() async {
    final errorCorreo = ValidadoresFormulario.validarCorreo(_correoCtrl.text);
    if (errorCorreo != null) {
      setState(() => _error = errorCorreo);
      return;
    }

    setState(() {
      _enviandoOtp = true;
      _error = null;
      _confirmacionOtp = null;
    });

    try {
      final respuesta = await ref
          .read(proveedorSesion.notifier)
          .solicitarOtp(correo: _correoCtrl.text);
      if (!mounted) return;
      final sufijoDemo = respuesta.codigoDemo != null
          ? ' Código de prueba: ${respuesta.codigoDemo}.'
          : '';
      setState(() => _confirmacionOtp = '${respuesta.mensaje}$sufijoDemo');
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensajeClaro);
    } finally {
      if (mounted) {
        setState(() => _enviandoOtp = false);
      }
    }
  }

  /// El inicio de sesión del backend no trae los datos de la empresa. Si esta
  /// consulta falla, el panel la vuelve a intentar.
  Future<EmpresaResumen?> _consultarMiEmpresa() async {
    try {
      final detalle = await ref
          .read(proveedorRepositorioEmpresas)
          .obtenerMiEmpresa();
      ref.read(proveedorSesion.notifier).actualizarEmpresa(detalle.empresa);
      return detalle.empresa;
    } on ExcepcionApi {
      return null;
    }
  }

  Future<void> _iniciarSesionEmpresa() async {
    if (!(_llaveFormularioLogin.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final sesion = await ref
          .read(proveedorSesion.notifier)
          .iniciarSesionCorreo(
            correo: _correoCtrl.text,
            contrasena: _contrasenaCtrl.text,
            codigoOtp: _otpLoginCtrl.text,
          );
      if (!mounted) return;
      if (sesion.rolActivo != RolUsuario.adminEmpresa) {
        await ref.read(proveedorSesion.notifier).cerrarSesion();
        if (!mounted) return;
        setState(
          () => _error =
              'Esta cuenta no administra una empresa. Entra desde el perfil '
              'que te corresponde.',
        );
        return;
      }
      final empresa = sesion.empresa ?? await _consultarMiEmpresa();
      if (!mounted) return;
      final debePagar =
          empresa != null &&
          empresa.estadoSuscripcion != EstadoSuscripcionEmpresa.activa;
      context.go(debePagar ? RutasApp.pagoWompiEmpresa : RutasApp.panelEmpresa);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensajeClaro);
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

  /// Fuera del recorrido de foco: la tecla "siguiente" del teclado debe pasar
  /// al próximo campo y no detenerse en el ojo.
  Widget _botonVerContrasena() {
    return Focus(
      canRequestFocus: false,
      descendantsAreTraversable: false,
      child: IconButton(
        onPressed: () =>
            setState(() => _ocultarContrasena = !_ocultarContrasena),
        tooltip: _ocultarContrasena
            ? 'Mostrar contraseña'
            : 'Ocultar contraseña',
        icon: Icon(
          _ocultarContrasena
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          size: 20,
          color: _EscenaEmpresa.textoSuave,
        ),
      ),
    );
  }

  // Los límites de cada campo son los de `RegistrarEmpresaPeticion` en el
  // backend; el correo usa el máximo de una dirección de correo (254).
  List<Widget> _camposDelPaso(int paso) {
    switch (paso) {
      case 0:
        return [
          _CampoEscenaEmpresa(
            etiqueta: 'Razón social',
            autocompletar: const [AutofillHints.organizationName],
            maximoCaracteres: 160,
            controlador: _razonSocialCtrl,
            sugerencia: 'Transportes del Valle S.A.S.',
            habilitado: !_cargando,
            validador: (v) => ValidadoresFormulario.validarTextoRequerido(
              v,
              etiqueta: 'la razón social',
            ),
          ),
          const SizedBox(height: 12),
          _CampoEscenaEmpresa(
            etiqueta: 'NIT',
            maximoCaracteres: 30,
            controlador: _nitCtrl,
            sugerencia: '900123456-7',
            cifrasTabulares: true,
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            validador: _validarNit,
            alEnviar: (_) => _continuar(),
          ),
        ];
      case 1:
        return [
          _CampoEscenaEmpresa(
            etiqueta: 'Correo corporativo',
            autocompletar: const [AutofillHints.email],
            maximoCaracteres: 254,
            controlador: _correoCtrl,
            sugerencia: 'admin@tuempresa.co',
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: _validarCorreo,
          ),
          const SizedBox(height: 12),
          _CampoEscenaEmpresa(
            etiqueta: 'Teléfono de contacto',
            autocompletar: const [AutofillHints.telephoneNumber],
            maximoCaracteres: 25,
            controlador: _telefonoCtrl,
            sugerencia: '+573001112233',
            tipoTeclado: TextInputType.phone,
            cifrasTabulares: true,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarTelefono,
          ),
          const SizedBox(height: 12),
          _CampoEscenaEmpresa(
            etiqueta: 'Dirección de la sede principal',
            autocompletar: const [AutofillHints.fullStreetAddress],
            maximoCaracteres: 200,
            controlador: _direccionCtrl,
            sugerencia: 'Calle 10 # 20-30, Cali',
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
          _CampoEscenaEmpresa(
            etiqueta: 'Contraseña administrativa',
            autocompletar: const [AutofillHints.newPassword],
            controlador: _contrasenaCtrl,
            sugerencia: 'Mínimo 8 caracteres',
            ocultarTexto: _ocultarContrasena,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaSegura,
            sufijo: _botonVerContrasena(),
          ),
          const SizedBox(height: 12),
          _CampoEscenaEmpresa(
            etiqueta: 'Confirmar contraseña',
            autocompletar: const [AutofillHints.newPassword],
            controlador: _confirmarCtrl,
            sugerencia: 'Repite la contraseña',
            ocultarTexto: _ocultarContrasena,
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
          const _AvisoEscenaEmpresa(
            mensaje: 'Al registrarte recibes el código de tu empresa. Tus conductores lo usan para entrar con su cédula.',
            esError: false,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _manejarVolver();
      },
      child: _escena(tema),
    );
  }

  Widget _escena(ThemeData tema) {
    return Scaffold(
      backgroundColor: _EscenaEmpresa.fondo,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Mismo encuadre con el que termina la transición de bienvenida.
          Image.asset(
            PantallaRegistroEmpresa.fotogramaFondo,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0A1D37), _EscenaEmpresa.fondo],
                ),
              ),
            ),
          ),
          // 2. Velo inferior para leer el panel sin tapar la oficina de arriba.
          IgnorePointer(
            child: FadeTransition(
              opacity: _opacidadVelo,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.42, 0.66, 1],
                    colors: [
                      Colors.black.withValues(alpha: 0.22),
                      Colors.transparent,
                      _EscenaEmpresa.fondo.withValues(alpha: 0.5),
                      _EscenaEmpresa.fondo.withValues(alpha: 0.86),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // 3. Barra superior y panel translúcido.
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: LayoutBuilder(
                  builder: (context, restricciones) {
                    // Deja a la vista la escena en pantallas altas; en las
                    // bajas el panel sube y la página se desplaza.
                    final aireEscena = (restricciones.maxHeight * 0.22).clamp(
                      12.0,
                      200.0,
                    );
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (restricciones.maxHeight - 24).clamp(
                            0.0,
                            double.infinity,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FadeTransition(
                              opacity: _opacidadVelo,
                              child: _BarraSuperiorEscena(
                                alVolver: _cargando ? null : _manejarVolver,
                                etiquetaVolver: _modoIniciarSesion
                                    ? 'Volver al registro'
                                    : 'Volver',
                              ),
                            ),
                            SizedBox(height: aireEscena),
                            FadeTransition(
                              opacity: _opacidadPanel,
                              child: SlideTransition(
                                position: _desplazamientoPanel,
                                child: _PanelTranslucido(
                                  child: _contenidoPanel(tema),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenidoPanel(ThemeData tema) {
    final duracion = MovimientoEmpresa.duracion(
      context,
      MovimientoEmpresa.paso,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _modoIniciarSesion
              ? 'Acceso para empresas de bus'
              : 'Registra tu empresa de bus',
          style: tema.textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _modoIniciarSesion
              ? 'Administra tu flota, turnos y suscripción con OTP.'
              : 'Obtén tu código único para vincular conductores y activar Wompi.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: _EscenaEmpresa.textoSuave,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: duracion,
          switchInCurve: MovimientoEmpresa.salida,
          switchOutCurve: MovimientoEmpresa.salida,
          layoutBuilder: (actual, previos) => Stack(
            alignment: Alignment.topCenter,
            children: [...previos, ?actual],
          ),
          child: _modoIniciarSesion
              ? KeyedSubtree(
                  key: const ValueKey('login-empresa'),
                  child: AutofillGroup(child: _formularioLogin()),
                )
              : KeyedSubtree(
                  key: const ValueKey('registro-empresa'),
                  child: _formularioRegistro(tema, duracion),
                ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _modoIniciarSesion
                  ? '¿Aún no registras tu empresa?'
                  : '¿Ya tienes cuenta?',
              style: tema.textTheme.bodyMedium?.copyWith(
                color: _EscenaEmpresa.textoSuave,
              ),
            ),
            TextButton(
              onPressed: _cargando ? null : _alternarModoAcceso,
              style: TextButton.styleFrom(
                foregroundColor: _EscenaEmpresa.enlace,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                _modoIniciarSesion ? 'Registrar empresa' : 'Inicia sesión',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _formularioRegistro(ThemeData tema, Duration duracion) {
    final esUltimoPaso = _paso == _nombresPasos.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IndicadorPasosEmpresa(pasos: _nombresPasos, pasoActual: _paso),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: duracion,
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
              autovalidateMode: AutovalidateMode.onUserInteractionIfError,
              key: _llavesPasos[_paso],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _descripcionesPasos[_paso],
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: _EscenaEmpresa.texto,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._camposDelPaso(_paso),
                ],
              ),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          _AvisoEscenaEmpresa(mensaje: _error!, esError: true),
        ],
        const SizedBox(height: 18),
        _BotonEscenaEmpresa(
          etiqueta: esUltimoPaso ? 'Registrar empresa' : 'Continuar',
          icono: esUltimoPaso
              ? Icons.apartment_rounded
              : Icons.arrow_forward_rounded,
          cargando: _cargando,
          alPresionar: _continuar,
        ),
        if (_paso > 0)
          TextButton(
            onPressed: _cargando ? null : () => _irAPaso(_paso - 1),
            style: TextButton.styleFrom(
              foregroundColor: _EscenaEmpresa.texto,
              minimumSize: const Size(48, 48),
            ),
            child: Text('Volver a ${_nombresPasos[_paso - 1]}'),
          ),
      ],
    );
  }

  Widget _formularioLogin() {
    return Form(
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      key: _llaveFormularioLogin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_confirmacionOtp != null) ...[
            _AvisoEscenaEmpresa(mensaje: _confirmacionOtp!, esError: false),
            const SizedBox(height: 8),
          ],
          _CampoEscenaEmpresa(
            etiqueta: 'Correo corporativo',
            autocompletar: const [AutofillHints.username, AutofillHints.email],
            maximoCaracteres: 254,
            sugerencia: 'admin@tuempresa.co',
            controlador: _correoCtrl,
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarCorreo,
          ),
          const SizedBox(height: 12),
          _CampoEscenaEmpresa(
            etiqueta: 'Contraseña',
            autocompletar: const [AutofillHints.password],
            sugerencia: 'Tu contraseña empresarial',
            controlador: _contrasenaCtrl,
            ocultarTexto: _ocultarContrasena,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaAcceso,
            sufijo: _botonVerContrasena(),
          ),
          const SizedBox(height: 12),
          _CampoEscenaEmpresa(
            etiqueta: 'Código OTP corporativo',
            autocompletar: const [AutofillHints.oneTimeCode],
            sugerencia: '123456',
            controlador: _otpLoginCtrl,
            tipoTeclado: TextInputType.number,
            accionTeclado: TextInputAction.done,
            cifrasTabulares: true,
            habilitado: !_cargando,
            maximoCaracteres: 6,
            formateadores: [FilteringTextInputFormatter.digitsOnly],
            validador: ValidadoresFormulario.validarCodigoOtp,
            alEnviar: (_) => _iniciarSesionEmpresa(),
            sufijo: TextButton(
              onPressed: (_cargando || _enviandoOtp)
                  ? null
                  : _solicitarOtpEmpresa,
              style: TextButton.styleFrom(
                foregroundColor: _EscenaEmpresa.enlace,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(
                _enviandoOtp ? 'Enviando…' : 'Enviar código',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            _AvisoEscenaEmpresa(mensaje: _error!, esError: true),
          ],
          const SizedBox(height: 20),
          _BotonEscenaEmpresa(
            etiqueta: 'Entrar al panel empresarial',
            icono: Icons.dashboard_outlined,
            cargando: _cargando,
            alPresionar: _iniciarSesionEmpresa,
          ),
        ],
      ),
    );
  }
}

/// Colores de la escena de registro, pensados para leerse sobre el panel
/// translúcido oscuro (todos pasan 4,5:1 sobre `panel`).
abstract final class _EscenaEmpresa {
  static const Color fondo = Color(0xFF040B16);
  static const Color panel = Color(0xFF071326);
  static const Color borde = Color(0x3D7DD3FC);
  static const Color texto = Color(0xFFE2E8F0);
  static const Color textoSuave = Color(0xFFCBD5E1);
  static const Color enlace = Color(0xFF7DB8FF);
  static const Color acento = Color(0xFF4BA3FF);
  static const Color error = Color(0xFFFCA5A5);
}

class _BarraSuperiorEscena extends StatelessWidget {
  const _BarraSuperiorEscena({
    required this.alVolver,
    required this.etiquetaVolver,
  });

  final VoidCallback? alVolver;
  final String etiquetaVolver;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: const Color(0xFFE0F2FE), fontWeight: FontWeight.w500);

    return Row(
      children: [
        // El área táctil mide 48 px aunque la píldora se vea más baja.
        Semantics(
          button: true,
          label: etiquetaVolver,
          excludeSemantics: true,
          child: InkWell(
            onTap: alVolver,
            borderRadius: BorderRadius.circular(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Center(
                widthFactor: 1,
                child: _Pildora(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.arrow_back_rounded,
                        color: Color(0xFFBAE6FD),
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text('Volver', style: estilo),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Rótulo de contexto: cede espacio antes que el botón de volver.
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: _Pildora(
              child: Text(
                'Empresa',
                style: estilo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pildora extends StatelessWidget {
  const _Pildora({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: _EscenaEmpresa.fondo.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x33BCE3FF), width: 0.9),
      ),
      child: child,
    );
  }
}

class _PanelTranslucido extends StatelessWidget {
  const _PanelTranslucido({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(24);
    return ClipRRect(
      borderRadius: radio,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radio,
            color: _EscenaEmpresa.panel.withValues(alpha: 0.82),
            border: Border.all(color: _EscenaEmpresa.borde),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CampoEscenaEmpresa extends StatelessWidget {
  const _CampoEscenaEmpresa({
    required this.etiqueta,
    required this.sugerencia,
    required this.controlador,
    required this.habilitado,
    this.tipoTeclado = TextInputType.text,
    this.accionTeclado = TextInputAction.next,
    this.ocultarTexto = false,
    this.cifrasTabulares = false,
    this.maximoCaracteres,
    this.formateadores,
    this.validador,
    this.alEnviar,
    this.sufijo,
    this.autocompletar,
  });

  final String etiqueta;
  final String sugerencia;
  final Iterable<String>? autocompletar;
  final TextEditingController controlador;
  final bool habilitado;
  final TextInputType tipoTeclado;
  final TextInputAction accionTeclado;
  final bool ocultarTexto;
  final bool cifrasTabulares;
  final int? maximoCaracteres;
  final List<TextInputFormatter>? formateadores;
  final String? Function(String?)? validador;
  final ValueChanged<String>? alEnviar;
  final Widget? sufijo;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    const bordeBase = UnderlineInputBorder(
      borderSide: BorderSide(color: Color(0x47BCE3FF)),
    );
    const bordeError = UnderlineInputBorder(
      borderSide: BorderSide(color: Color(0xFFF87171), width: 1.4),
    );

    return TextFormField(
      controller: controlador,
      enabled: habilitado,
      autofillHints: autocompletar,
      keyboardType: tipoTeclado,
      textInputAction: accionTeclado,
      obscureText: ocultarTexto,
      maxLength: maximoCaracteres,
      inputFormatters: formateadores,
      validator: validador,
      onFieldSubmitted: alEnviar,
      cursorColor: _EscenaEmpresa.acento,
      style: texto.bodyLarge?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w500,
        fontFeatures: cifrasTabulares
            ? const [FontFeature.tabularFigures()]
            : null,
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        hintText: sugerencia,
        // El límite se respeta sin mostrar el contador "0/160".
        counterText: '',
        filled: false,
        contentPadding: const EdgeInsets.only(top: 10, bottom: 10),
        labelStyle: texto.bodyMedium?.copyWith(
          color: _EscenaEmpresa.textoSuave,
        ),
        floatingLabelStyle: texto.bodyMedium?.copyWith(
          color: const Color(0xFF93C5FD),
          fontWeight: FontWeight.w500,
        ),
        hintStyle: texto.bodyMedium?.copyWith(color: const Color(0xFF94A3B8)),
        errorStyle: texto.bodySmall?.copyWith(
          color: _EscenaEmpresa.error,
          height: 1.25,
        ),
        errorMaxLines: 3,
        suffixIcon: sufijo,
        enabledBorder: bordeBase,
        disabledBorder: bordeBase,
        border: bordeBase,
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: _EscenaEmpresa.acento, width: 1.4),
        ),
        errorBorder: bordeError,
        focusedErrorBorder: bordeError,
      ),
    );
  }
}

class _BotonEscenaEmpresa extends StatelessWidget {
  const _BotonEscenaEmpresa({
    required this.etiqueta,
    required this.icono,
    required this.cargando,
    required this.alPresionar,
  });

  final String etiqueta;
  final IconData icono;
  final bool cargando;
  final VoidCallback alPresionar;

  // Azul más profundo que el del diseño original para que el texto blanco
  // pase 4,5:1 en todo el degradado.
  static const _degradado = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1A6AE0), Color(0xFF0B4CC8)],
  );

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(28);
    final estilo = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
    );

    return PresionableEmpresa(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radio,
          gradient: _degradado,
          border: Border.all(color: const Color(0x5C93C5FD)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x3D1D6FFF),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radio,
            splashColor: Colors.white.withValues(alpha: 0.18),
            highlightColor: Colors.white.withValues(alpha: 0.06),
            onTap: cargando
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    alPresionar();
                  },
            child: SizedBox(
              height: 52,
              child: Center(
                child: cargando
                    ? Semantics(
                        label: '$etiqueta, procesando',
                        child: const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                etiqueta,
                                style: estilo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(icono, color: Colors.white, size: 20),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AvisoEscenaEmpresa extends StatelessWidget {
  const _AvisoEscenaEmpresa({required this.mensaje, required this.esError});

  final String mensaje;
  final bool esError;

  @override
  Widget build(BuildContext context) {
    final colorBorde = esError
        ? const Color(0xFFF87171)
        : const Color(0xFF60A5FA);
    final colorTexto = esError
        ? const Color(0xFFFECACA)
        : const Color(0xFFDBEAFE);

    return Semantics(
      liveRegion: esError,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colorBorde.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorBorde.withValues(alpha: 0.34)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              esError
                  ? Icons.error_outline_rounded
                  : Icons.info_outline_rounded,
              size: 18,
              color: colorTexto,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mensaje,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colorTexto, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
