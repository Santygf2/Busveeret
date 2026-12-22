import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';
import '../../../autenticacion/modelos/modelos_autenticacion.dart';

/// Pantalla cinematográfica de registro y acceso corporativo para **Empresa**:
/// enlaza sin cortes con el fotograma final de `empresa_registro.mp4`, conserva
/// despejada la oficina de control de flota en la parte superior y despliega
/// de forma escalonada el contenedor translúcido inferior con cambio en sitio
/// entre **Registrar empresa** e **Iniciar sesión** (con OTP corporativo).
class PantallaRegistroEmpresa extends ConsumerStatefulWidget {
  const PantallaRegistroEmpresa({super.key});

  @override
  ConsumerState<PantallaRegistroEmpresa> createState() =>
      _PantallaRegistroEmpresaState();
}

class _PantallaRegistroEmpresaState
    extends ConsumerState<PantallaRegistroEmpresa>
    with SingleTickerProviderStateMixin {
  final _llaveFormularioRegistro = GlobalKey<FormState>();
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
  late final Animation<double> _opacidadVeloYBarra;
  late final Animation<double> _opacidadTarjeta;
  late final Animation<Offset> _desplazamientoTarjeta;
  late final Animation<double> _escalaTarjeta;

  bool _modoIniciarSesion = false;
  bool _ocultarContrasena = true;
  bool _cargando = false;
  bool _enviandoOtp = false;
  String? _error;
  String? _confirmacionOtp;

  @override
  void initState() {
    super.initState();
    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    _opacidadVeloYBarra = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.0, 0.40, curve: Curves.easeOut),
    );
    _opacidadTarjeta = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.10, 0.56, curve: Curves.easeOutCubic),
    );
    _desplazamientoTarjeta = Tween<Offset>(
      begin: const Offset(0, 0.10),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.10, 0.62, curve: Curves.easeOutQuart),
      ),
    );
    _escalaTarjeta = Tween<double>(
      begin: 0.96,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: const Interval(0.10, 0.60, curve: Curves.easeOutCubic),
      ),
    );
    _controladorEntrada.forward();
  }

  Widget _envolverEntradaEscalonada({
    required double inicio,
    required double fin,
    required Widget child,
    double desplazamientoY = 0.08,
  }) {
    final curvaOpacidad = CurvedAnimation(
      parent: _controladorEntrada,
      curve: Interval(inicio, fin, curve: Curves.easeOut),
    );
    final desplazamiento = Tween<Offset>(
      begin: Offset(0, desplazamientoY),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controladorEntrada,
        curve: Interval(inicio, fin, curve: Curves.easeOutCubic),
      ),
    );

    return FadeTransition(
      opacity: curvaOpacidad,
      child: SlideTransition(
        position: desplazamiento,
        child: child,
      ),
    );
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

  Future<void> _registrarEmpresa() async {
    if (!(_llaveFormularioRegistro.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      await ref.read(proveedorSesion.notifier).registrarEmpresa(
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
      setState(() => _error = e.mensaje);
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
      setState(() {
        _confirmacionOtp = '${respuesta.mensaje}$sufijoDemo';
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _enviandoOtp = false);
      }
    }
  }

  Future<void> _iniciarSesionEmpresa() async {
    if (!(_llaveFormularioLogin.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final sesion =
          await ref.read(proveedorSesion.notifier).iniciarSesionCorreo(
                correo: _correoCtrl.text,
                contrasena: _contrasenaCtrl.text,
                codigoOtp: _otpLoginCtrl.text,
              );
      if (!mounted) return;
      final pendientePago = sesion.empresa?.estadoSuscripcion ==
          EstadoSuscripcionEmpresa.pendientePago;
      context.go(
        pendientePago ? RutasApp.pagoWompiEmpresa : RutasApp.panelEmpresa,
      );
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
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

  void _manejarVolver() {
    HapticFeedback.selectionClick();
    if (_modoIniciarSesion) {
      setState(() {
        _modoIniciarSesion = false;
        _error = null;
        _confirmacionOtp = null;
      });
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RutasApp.splash);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Fotograma final exacto de `empresa_registro.mp4` con encuadre idéntico
          // al de la transición para lograr continuidad absoluta sin cortes.
          Image.asset(
            'assets/imagenes/transicion_empresa/frame_47.webp',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) => const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF0A1D37),
                    Color(0xFF040B16),
                  ],
                ),
              ),
            ),
          ),

          // 2. Velo sutil en zona inferior para contraste sin alterar la oficina arriba
          IgnorePointer(
            child: FadeTransition(
              opacity: _opacidadVeloYBarra,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.46, 0.68, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.22),
                      Colors.transparent,
                      const Color(0xFF040B16).withValues(alpha: 0.44),
                      const Color(0xFF040B16).withValues(alpha: 0.80),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Barra superior discreta y contenedor translúcido entrando suavemente abajo
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: LayoutBuilder(
                  builder: (context, innerConstraints) {
                    final separacionEscena =
                        (innerConstraints.maxHeight * 0.26).clamp(18.0, 220.0);

                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: innerConstraints.maxHeight,
                        ),
                        child: IntrinsicHeight(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                FadeTransition(
                                  opacity: _opacidadVeloYBarra,
                                  child: Row(
                                    children: [
                                      _PildoraEmpresaDiscreta(
                                        alPresionar:
                                            _cargando ? null : _manejarVolver,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.arrow_back_rounded,
                                              color: Color(0xFFBAE6FD),
                                              size: 16,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Volver',
                                              style: GoogleFonts.barlow(
                                                color: const Color(0xFFE0F2FE),
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Spacer(),
                                      _PildoraEmpresaDiscreta(
                                        child: Text(
                                          'Empresa',
                                          style: GoogleFonts.barlow(
                                            color: const Color(0xFFCBD5E1),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                SizedBox(height: separacionEscena),
                                const Spacer(),

                                FadeTransition(
                                  opacity: _opacidadTarjeta,
                                  child: SlideTransition(
                                    position: _desplazamientoTarjeta,
                                    child: ScaleTransition(
                                      scale: _escalaTarjeta,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(24),
                                        child: BackdropFilter(
                                          filter: ImageFilter.blur(
                                            sigmaX: 12,
                                            sigmaY: 12,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.fromLTRB(
                                              22,
                                              20,
                                              22,
                                              18,
                                            ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                color: const Color(0xFF071326)
                                                    .withValues(alpha: 0.72),
                                                border: Border.all(
                                                  color: const Color(0xFF7DD3FC)
                                                      .withValues(alpha: 0.24),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  _envolverEntradaEscalonada(
                                                    inicio: 0.16,
                                                    fin: 0.54,
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .stretch,
                                                      children: [
                                                        Text(
                                                          _modoIniciarSesion
                                                              ? 'Acceso para empresas de bus'
                                                              : 'Registra tu empresa de bus',
                                                          style: GoogleFonts
                                                              .barlow(
                                                            color: Colors.white,
                                                            fontSize: 21.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            height: 1.15,
                                                            letterSpacing: -0.2,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                        Text(
                                                          _modoIniciarSesion
                                                              ? 'Administra tu flota, turnos y suscripción con OTP.'
                                                              : 'Obtén tu código único para vincular conductores y activar Wompi.',
                                                          style: GoogleFonts
                                                              .barlow(
                                                            color: const Color(
                                                              0xFFCBD5E1,
                                                            ).withValues(
                                                              alpha: 0.85,
                                                            ),
                                                            fontSize: 13,
                                                            height: 1.35,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),

                                                  if (_error != null) ...[
                                                    const SizedBox(height: 12),
                                                    _AvisoEmpresaMinimalista(
                                                      mensaje: _error!,
                                                      esError: true,
                                                    ),
                                                  ],

                                                  const SizedBox(height: 14),

                                                  AnimatedSwitcher(
                                                    duration: const Duration(
                                                      milliseconds: 280,
                                                    ),
                                                    switchInCurve:
                                                        Curves.easeOutCubic,
                                                    switchOutCurve:
                                                        Curves.easeInCubic,
                                                    child: _modoIniciarSesion
                                                        ? _construirFormularioLogin()
                                                        : _construirFormularioRegistro(),
                                                  ),

                                                  const SizedBox(height: 14),

                                                  _envolverEntradaEscalonada(
                                                    inicio: 0.70,
                                                    fin: 1.0,
                                                    child: Wrap(
                                                      alignment:
                                                          WrapAlignment.center,
                                                      crossAxisAlignment:
                                                          WrapCrossAlignment
                                                              .center,
                                                      children: [
                                                        Text(
                                                          _modoIniciarSesion
                                                              ? '¿Aún no registras tu empresa? '
                                                              : '¿Ya tienes cuenta? ',
                                                          style: GoogleFonts
                                                              .barlow(
                                                            color: const Color(
                                                              0xFFCBD5E1,
                                                            ).withValues(
                                                              alpha: 0.85,
                                                            ),
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                        GestureDetector(
                                                          onTap: _cargando
                                                              ? null
                                                              : _alternarModoAcceso,
                                                          behavior:
                                                              HitTestBehavior
                                                                  .opaque,
                                                          child: Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              vertical: 4,
                                                              horizontal: 2,
                                                            ),
                                                            child: Text(
                                                              _modoIniciarSesion
                                                                  ? 'Registrar empresa'
                                                                  : 'Inicia sesión',
                                                              style: GoogleFonts
                                                                  .barlow(
                                                                color:
                                                                    const Color(
                                                                  0xFF60A5FA,
                                                                ),
                                                                fontSize: 13,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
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

  Widget _construirFormularioRegistro() {
    return Form(
      key: _llaveFormularioRegistro,
      child: Column(
        key: const ValueKey('formulario-registro-empresa'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _envolverEntradaEscalonada(
            inicio: 0.22,
            fin: 0.56,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'Razón social',
              sugerencia: 'Transportes del Valle S.A.S.',
              controlador: _razonSocialCtrl,
              habilitado: !_cargando,
              validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                v,
                etiqueta: 'la razón social',
              ),
            ),
          ),
          const SizedBox(height: 11),
          _envolverEntradaEscalonada(
            inicio: 0.28,
            fin: 0.62,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'NIT',
              sugerencia: '900123456-7',
              controlador: _nitCtrl,
              habilitado: !_cargando,
              validador: ValidadoresFormulario.validarNit,
            ),
          ),
          const SizedBox(height: 11),
          _envolverEntradaEscalonada(
            inicio: 0.34,
            fin: 0.68,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'Correo corporativo',
              sugerencia: 'admin@tuempresa.co',
              controlador: _correoCtrl,
              tipoTeclado: TextInputType.emailAddress,
              habilitado: !_cargando,
              validador: ValidadoresFormulario.validarCorreo,
            ),
          ),
          const SizedBox(height: 11),
          _envolverEntradaEscalonada(
            inicio: 0.40,
            fin: 0.74,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'Teléfono de contacto',
              sugerencia: '+573001112233',
              controlador: _telefonoCtrl,
              tipoTeclado: TextInputType.phone,
              habilitado: !_cargando,
              validador: ValidadoresFormulario.validarTelefono,
            ),
          ),
          const SizedBox(height: 11),
          _envolverEntradaEscalonada(
            inicio: 0.46,
            fin: 0.80,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'Dirección de la sede principal',
              sugerencia: 'Calle 10 # 20-30, Cali',
              controlador: _direccionCtrl,
              habilitado: !_cargando,
              validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                v,
                etiqueta: 'la dirección',
                minimo: 4,
              ),
            ),
          ),
          const SizedBox(height: 11),
          _envolverEntradaEscalonada(
            inicio: 0.52,
            fin: 0.86,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'Contraseña administrativa',
              sugerencia: 'Mínimo 8 caracteres',
              controlador: _contrasenaCtrl,
              ocultarTexto: _ocultarContrasena,
              habilitado: !_cargando,
              validador: ValidadoresFormulario.validarContrasenaSegura,
              sufijo: IconButton(
                onPressed: () =>
                    setState(() => _ocultarContrasena = !_ocultarContrasena),
                splashRadius: 18,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  _ocultarContrasena
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                  color: const Color(0xFF94A3B8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 11),
          _envolverEntradaEscalonada(
            inicio: 0.58,
            fin: 0.90,
            child: _CampoEmpresaMinimalista(
              etiqueta: 'Confirmar contraseña',
              sugerencia: 'Repite la contraseña',
              controlador: _confirmarCtrl,
              ocultarTexto: _ocultarContrasena,
              accionTeclado: TextInputAction.done,
              habilitado: !_cargando,
              validador: (v) =>
                  ValidadoresFormulario.validarConfirmacionContrasena(
                v,
                _contrasenaCtrl.text,
              ),
              alEnviar: (_) => _registrarEmpresa(),
            ),
          ),
          const SizedBox(height: 18),
          _envolverEntradaEscalonada(
            inicio: 0.64,
            fin: 0.96,
            desplazamientoY: 0.14,
            child: _BotonEmpresaMinimalista(
              etiqueta: 'Registrar empresa',
              cargando: _cargando,
              alPresionar: _registrarEmpresa,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirFormularioLogin() {
    return Form(
      key: _llaveFormularioLogin,
      child: Column(
        key: const ValueKey('formulario-login-empresa'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_confirmacionOtp != null) ...[
            _AvisoEmpresaMinimalista(
              mensaje: _confirmacionOtp!,
              esError: false,
            ),
            const SizedBox(height: 12),
          ],
          _CampoEmpresaMinimalista(
            etiqueta: 'Correo corporativo',
            sugerencia: 'admin@transvalle.co',
            controlador: _correoCtrl,
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarCorreo,
          ),
          const SizedBox(height: 14),
          _CampoEmpresaMinimalista(
            etiqueta: 'Contraseña',
            sugerencia: 'Tu contraseña empresarial',
            controlador: _contrasenaCtrl,
            ocultarTexto: _ocultarContrasena,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaAcceso,
            sufijo: IconButton(
              onPressed: () =>
                  setState(() => _ocultarContrasena = !_ocultarContrasena),
              splashRadius: 18,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                _ocultarContrasena
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _CampoEmpresaMinimalista(
            etiqueta: 'Código OTP corporativo',
            sugerencia: '123456',
            controlador: _otpLoginCtrl,
            tipoTeclado: TextInputType.number,
            accionTeclado: TextInputAction.done,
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
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _enviandoOtp ? 'Enviando...' : 'Enviar código',
                style: GoogleFonts.barlow(
                  color: const Color(0xFF60A5FA),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _BotonEmpresaMinimalista(
            etiqueta: 'Entrar al panel empresarial',
            cargando: _cargando,
            alPresionar: _iniciarSesionEmpresa,
          ),
        ],
      ),
    );
  }
}

class _PildoraEmpresaDiscreta extends StatelessWidget {
  const _PildoraEmpresaDiscreta({
    required this.child,
    this.alPresionar,
  });

  final Widget child;
  final VoidCallback? alPresionar;

  @override
  Widget build(BuildContext context) {
    final contenido = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF040B16).withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFBCE3FF).withValues(alpha: 0.20),
          width: 0.9,
        ),
      ),
      child: child,
    );

    if (alPresionar == null) return contenido;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: alPresionar,
        borderRadius: BorderRadius.circular(20),
        child: contenido,
      ),
    );
  }
}

class _CampoEmpresaMinimalista extends StatelessWidget {
  const _CampoEmpresaMinimalista({
    required this.etiqueta,
    required this.sugerencia,
    required this.controlador,
    required this.habilitado,
    this.tipoTeclado = TextInputType.text,
    this.accionTeclado = TextInputAction.next,
    this.ocultarTexto = false,
    this.maximoCaracteres,
    this.formateadores,
    this.validador,
    this.alEnviar,
    this.sufijo,
  });

  final String etiqueta;
  final String sugerencia;
  final TextEditingController controlador;
  final bool habilitado;
  final TextInputType tipoTeclado;
  final TextInputAction accionTeclado;
  final bool ocultarTexto;
  final int? maximoCaracteres;
  final List<TextInputFormatter>? formateadores;
  final String? Function(String?)? validador;
  final ValueChanged<String>? alEnviar;
  final Widget? sufijo;

  @override
  Widget build(BuildContext context) {
    final bordeBase = UnderlineInputBorder(
      borderSide: BorderSide(
        color: const Color(0xFFBCE3FF).withValues(alpha: 0.26),
        width: 1,
      ),
    );

    return TextFormField(
      controller: controlador,
      enabled: habilitado,
      keyboardType: tipoTeclado,
      textInputAction: accionTeclado,
      obscureText: ocultarTexto,
      maxLength: maximoCaracteres,
      inputFormatters: formateadores,
      validator: validador,
      onFieldSubmitted: alEnviar,
      cursorColor: const Color(0xFF4BA3FF),
      style: GoogleFonts.barlow(
        color: Colors.white,
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        hintText: sugerencia,
        counterText: '',
        isDense: true,
        filled: false,
        contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
        labelStyle: GoogleFonts.barlow(
          color: const Color(0xFFCBD5E1).withValues(alpha: 0.78),
          fontSize: 13,
          fontWeight: FontWeight.w400,
        ),
        floatingLabelStyle: GoogleFonts.barlow(
          color: const Color(0xFF93C5FD),
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: GoogleFonts.barlow(
          color: const Color(0xFF94A3B8).withValues(alpha: 0.50),
          fontSize: 13.5,
        ),
        errorStyle: GoogleFonts.barlow(
          color: const Color(0xFFFCA5A5),
          fontSize: 11.5,
          height: 1.2,
        ),
        errorMaxLines: 2,
        suffixIcon: sufijo,
        suffixIconConstraints: const BoxConstraints(minHeight: 28),
        enabledBorder: bordeBase,
        disabledBorder: bordeBase,
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(
            color: Color(0xFF4BA3FF),
            width: 1.4,
          ),
        ),
        errorBorder: const UnderlineInputBorder(
          borderSide: BorderSide(
            color: Color(0xFFF87171),
            width: 1.2,
          ),
        ),
        focusedErrorBorder: const UnderlineInputBorder(
          borderSide: BorderSide(
            color: Color(0xFFF87171),
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

class _BotonEmpresaMinimalista extends StatefulWidget {
  const _BotonEmpresaMinimalista({
    required this.etiqueta,
    required this.cargando,
    required this.alPresionar,
  });

  final String etiqueta;
  final bool cargando;
  final VoidCallback alPresionar;

  @override
  State<_BotonEmpresaMinimalista> createState() =>
      _BotonEmpresaMinimalistaState();
}

class _BotonEmpresaMinimalistaState extends State<_BotonEmpresaMinimalista> {
  bool _presionado = false;

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(28);
    return AnimatedScale(
      scale: _presionado ? 0.975 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 46,
        decoration: BoxDecoration(
          borderRadius: radio,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _presionado
                ? const [Color(0xFF3A94FF), Color(0xFF1460EA)]
                : const [Color(0xFF2484FF), Color(0xFF0B52DE)],
          ),
          border: Border.all(
            color: const Color(0xFF93C5FD)
                .withValues(alpha: _presionado ? 0.78 : 0.36),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1D6FFF)
                  .withValues(alpha: _presionado ? 0.40 : 0.24),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radio,
            splashColor: Colors.white.withValues(alpha: 0.20),
            highlightColor: Colors.white.withValues(alpha: 0.08),
            onHighlightChanged: (activo) {
              if (_presionado != activo) {
                setState(() => _presionado = activo);
              }
            },
            onTap: widget.cargando
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    widget.alPresionar();
                  },
            child: Center(
              child: widget.cargando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.etiqueta,
                      style: GoogleFonts.barlow(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AvisoEmpresaMinimalista extends StatelessWidget {
  const _AvisoEmpresaMinimalista({
    required this.mensaje,
    required this.esError,
  });

  final String mensaje;
  final bool esError;

  @override
  Widget build(BuildContext context) {
    final colorBorde =
        esError ? const Color(0xFFF87171) : const Color(0xFF60A5FA);
    final colorTexto =
        esError ? const Color(0xFFFECACA) : const Color(0xFFDBEAFE);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorBorde.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorBorde.withValues(alpha: 0.34),
          width: 0.9,
        ),
      ),
      child: Text(
        mensaje,
        style: GoogleFonts.barlow(
          color: colorTexto,
          fontSize: 12.5,
          height: 1.3,
        ),
      ),
    );
  }
}
