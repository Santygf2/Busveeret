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

/// Pantalla minimalista de registro para Pasajero sobre fondo nocturno de parada
/// de bus: mantiene la escena de los pasajeros despejada en la parte superior y
/// acomoda el formulario de forma ordenada dentro de un contenedor translúcido
/// en la zona inferior vacía.
class PantallaRegistroPasajero extends ConsumerStatefulWidget {
  const PantallaRegistroPasajero({super.key});

  @override
  ConsumerState<PantallaRegistroPasajero> createState() =>
      _PantallaRegistroPasajeroState();
}

class _PantallaRegistroPasajeroState
    extends ConsumerState<PantallaRegistroPasajero>
    with SingleTickerProviderStateMixin {
  final _llaveFormularioDatos = GlobalKey<FormState>();
  final _llaveFormularioOtp = GlobalKey<FormState>();
  final _llaveFormularioLogin = GlobalKey<FormState>();

  final _nombreCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _contrasenaCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  late final AnimationController _controladorEntrada;
  late final Animation<double> _opacidadVeloYBarra;
  late final Animation<double> _opacidadTarjeta;
  late final Animation<Offset> _desplazamientoTarjeta;
  late final Animation<double> _escalaTarjeta;

  bool _modoIniciarSesion = false;
  bool _pasoVerificacion = false;
  bool _ocultarContrasena = true;
  bool _cargando = false;
  bool _reenviandoOtp = false;
  String? _errorFormulario;
  String? _mensajeOtp;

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

  /// Aplica una aparición escalonada suave (fade + elevación sutil) a cada
  /// apartado del formulario para que brote de forma orgánica sin brincos.
  Widget _envolverEntradaEscalonada({
    required double inicio,
    required double fin,
    required Widget child,
    double desplazamientoY = 0.10,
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
    _nombreCtrl.dispose();
    _correoCtrl.dispose();
    _contrasenaCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _navegarSegunSesion(SesionActiva sesion) {
    if (!mounted) return;
    switch (sesion.rolActivo) {
      case RolUsuario.pasajero:
        context.go(RutasApp.panelPasajero);
      case RolUsuario.conductorParticular:
        context.go(RutasApp.panelConductorParticular);
      case RolUsuario.conductorBus:
        context.go(RutasApp.panelConductorBus);
      case RolUsuario.adminEmpresa:
        final pendientePago = sesion.empresa?.estadoSuscripcion ==
            EstadoSuscripcionEmpresa.pendientePago;
        context.go(
          pendientePago ? RutasApp.pagoWompiEmpresa : RutasApp.panelEmpresa,
        );
      case RolUsuario.superadmin:
        context.go(RutasApp.panelSuperAdmin);
    }
  }

  Future<void> _continuarAVerificacion() async {
    if (!(_llaveFormularioDatos.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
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
        _pasoVerificacion = true;
        _mensajeOtp = '${respuesta.mensaje}$sufijoDemo';
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _errorFormulario = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _reenviarCodigo() async {
    setState(() {
      _reenviandoOtp = true;
      _errorFormulario = null;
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
        _mensajeOtp = '${respuesta.mensaje}$sufijoDemo';
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _errorFormulario = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _reenviandoOtp = false);
      }
    }
  }

  Future<void> _finalizarRegistro() async {
    if (!(_llaveFormularioOtp.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final sesion =
          await ref.read(proveedorSesion.notifier).registrarUsuario(
                correo: _correoCtrl.text,
                contrasena: _contrasenaCtrl.text,
                nombreCompleto: _nombreCtrl.text,
                codigoOtp: _otpCtrl.text,
              );
      _navegarSegunSesion(sesion);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _errorFormulario = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _iniciarSesionEnSitio() async {
    if (!(_llaveFormularioLogin.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final sesion = await ref
          .read(proveedorSesion.notifier)
          .iniciarSesionCorreo(
            correo: _correoCtrl.text,
            contrasena: _contrasenaCtrl.text,
          );
      _navegarSegunSesion(sesion);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _errorFormulario = e.mensaje);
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
      _pasoVerificacion = false;
      _errorFormulario = null;
      _mensajeOtp = null;
    });
  }

  void _manejarVolver() {
    HapticFeedback.selectionClick();
    if (_pasoVerificacion) {
      setState(() {
        _pasoVerificacion = false;
        _errorFormulario = null;
      });
      return;
    }
    if (_modoIniciarSesion) {
      setState(() {
        _modoIniciarSesion = false;
        _errorFormulario = null;
      });
      return;
    }
    context.go(RutasApp.splash);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Fotograma final exacto de `pasajeros_registro.mp4` con el mismo
          // encuadre `BoxFit.cover` + `Alignment.center` de la transición para
          // lograr continuidad absoluta ("un solo mundo") sin saltos ni parpadeos.
          Image.asset(
            'assets/imagenes/transicion_pasajero/frame_47.webp',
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

          // 2. Suavizado inferior sutil para legibilidad del formulario sin alterar
          // la nitidez de la escena superior de los pasajeros en la parada.
          IgnorePointer(
            child: FadeTransition(
              opacity: _opacidadVeloYBarra,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.48, 0.72, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.24),
                      Colors.transparent,
                      const Color(0xFF040B16).withValues(alpha: 0.35),
                      const Color(0xFF040B16).withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Contenido ordenado: barra superior discreta y formulario translúcido
          // entrando dinámicamente desde abajo sobre la zona vacía.
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: LayoutBuilder(
                  builder: (context, innerConstraints) {
                    // Reserva visual sobre los pasajeros para que el formulario repose abajo
                    final separacionEscena =
                        (innerConstraints.maxHeight * 0.32).clamp(24.0, 260.0);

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
                                // Barra superior mínima sin tapar a los pasajeros
                                FadeTransition(
                                  opacity: _opacidadVeloYBarra,
                                  child: Row(
                                    children: [
                                      _PildoraSuperiorDiscreta(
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
                                      _PildoraSuperiorDiscreta(
                                        child: Text(
                                          'Pasajero',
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

                                // Contenedor translúcido ordenado entrando suavemente abajo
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
                                                color: const Color(0xFF071528)
                                                    .withValues(alpha: 0.44),
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                                border: Border.all(
                                                  color: const Color(0xFFBCE3FF)
                                                      .withValues(alpha: 0.22),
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
                                                    desplazamientoY: 0.08,
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .stretch,
                                                      children: [
                                                        Text(
                                                          _modoIniciarSesion
                                                              ? 'Inicia sesión'
                                                              : _pasoVerificacion
                                                                  ? 'Verifica tu correo'
                                                                  : 'Crea tu cuenta',
                                                          style: GoogleFonts
                                                              .barlow(
                                                            color: Colors.white,
                                                            fontSize: 22,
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
                                                              ? 'Ingresa con tu cuenta de pasajero.'
                                                              : _pasoVerificacion
                                                                  ? 'Código enviado a ${ValidadoresFormulario.normalizarCorreo(_correoCtrl.text)}.'
                                                                  : 'Solo lo esencial para ubicar buses y viajes.',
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

                                                  if (_errorFormulario !=
                                                      null) ...[
                                                    const SizedBox(height: 12),
                                                    _AvisoMinimalista(
                                                      mensaje:
                                                          _errorFormulario!,
                                                      esError: true,
                                                    ),
                                                  ],

                                                  const SizedBox(height: 16),

                                                  AnimatedSwitcher(
                                                    duration: const Duration(
                                                      milliseconds: 280,
                                                    ),
                                                    switchInCurve:
                                                        Curves.easeOutCubic,
                                                    switchOutCurve:
                                                        Curves.easeInCubic,
                                                    child: _modoIniciarSesion
                                                        ? _construirPasoInicioSesion()
                                                        : _pasoVerificacion
                                                            ? _construirPasoOtp()
                                                            : _construirPasoDatos(),
                                                  ),

                                                  const SizedBox(height: 14),

                                                  _envolverEntradaEscalonada(
                                                    inicio: 0.70,
                                                    fin: 1.0,
                                                    desplazamientoY: 0.08,
                                                    child: Wrap(
                                                      alignment:
                                                          WrapAlignment.center,
                                                      crossAxisAlignment:
                                                          WrapCrossAlignment
                                                              .center,
                                                      children: [
                                                        Text(
                                                          _modoIniciarSesion
                                                              ? '¿Aún no tienes cuenta? '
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
                                                                  ? 'Crear cuenta'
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

  Widget _construirPasoInicioSesion() {
    return Form(
      key: _llaveFormularioLogin,
      child: Column(
        key: const ValueKey('paso-login-pasajero'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CampoLineaMinimalista(
            etiqueta: 'Correo electrónico',
            sugerencia: 'camila@busveeret.co',
            controlador: _correoCtrl,
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarCorreo,
          ),
          const SizedBox(height: 14),
          _CampoLineaMinimalista(
            etiqueta: 'Contraseña',
            sugerencia: 'Tu contraseña',
            controlador: _contrasenaCtrl,
            ocultarTexto: _ocultarContrasena,
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaAcceso,
            alEnviar: (_) => _iniciarSesionEnSitio(),
            sufijo: IconButton(
              onPressed: () =>
                  setState(() => _ocultarContrasena = !_ocultarContrasena),
              splashRadius: 18,
              visualDensity: VisualDensity.compact,
              tooltip: _ocultarContrasena
                  ? 'Mostrar contraseña'
                  : 'Ocultar contraseña',
              icon: Icon(
                _ocultarContrasena
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _BotonMinimalistaPasajero(
            etiqueta: 'Entrar como pasajero',
            cargando: _cargando,
            alPresionar: _iniciarSesionEnSitio,
          ),
        ],
      ),
    );
  }

  Widget _construirPasoDatos() {
    return Form(
      key: _llaveFormularioDatos,
      child: Column(
        key: const ValueKey('paso-datos-pasajero'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _envolverEntradaEscalonada(
            inicio: 0.24,
            fin: 0.62,
            child: _CampoLineaMinimalista(
              etiqueta: 'Nombre completo',
              sugerencia: 'Camila Pérez',
              controlador: _nombreCtrl,
              tipoTeclado: TextInputType.name,
              habilitado: !_cargando,
              validador: (valor) => ValidadoresFormulario.validarTextoRequerido(
                valor,
                etiqueta: 'tu nombre completo',
              ),
            ),
          ),
          const SizedBox(height: 14),
          _envolverEntradaEscalonada(
            inicio: 0.36,
            fin: 0.74,
            child: _CampoLineaMinimalista(
              etiqueta: 'Correo electrónico',
              sugerencia: 'camila@correo.com',
              controlador: _correoCtrl,
              tipoTeclado: TextInputType.emailAddress,
              habilitado: !_cargando,
              validador: ValidadoresFormulario.validarCorreo,
            ),
          ),
          const SizedBox(height: 14),
          _envolverEntradaEscalonada(
            inicio: 0.48,
            fin: 0.84,
            child: _CampoLineaMinimalista(
              etiqueta: 'Contraseña',
              sugerencia: 'Mínimo 8 caracteres',
              controlador: _contrasenaCtrl,
              ocultarTexto: _ocultarContrasena,
              accionTeclado: TextInputAction.done,
              habilitado: !_cargando,
              validador: ValidadoresFormulario.validarContrasenaSegura,
              alEnviar: (_) => _continuarAVerificacion(),
              sufijo: IconButton(
                onPressed: () =>
                    setState(() => _ocultarContrasena = !_ocultarContrasena),
                splashRadius: 18,
                visualDensity: VisualDensity.compact,
                tooltip: _ocultarContrasena
                    ? 'Mostrar contraseña'
                    : 'Ocultar contraseña',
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
          const SizedBox(height: 20),
          _envolverEntradaEscalonada(
            inicio: 0.60,
            fin: 0.96,
            desplazamientoY: 0.14,
            child: _BotonMinimalistaPasajero(
              etiqueta: 'Continuar',
              cargando: _cargando,
              alPresionar: _continuarAVerificacion,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirPasoOtp() {
    return Form(
      key: _llaveFormularioOtp,
      child: Column(
        key: const ValueKey('paso-otp-pasajero'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_mensajeOtp != null) ...[
            _AvisoMinimalista(
              mensaje: _mensajeOtp!,
              esError: false,
            ),
            const SizedBox(height: 14),
          ],
          _CampoLineaMinimalista(
            etiqueta: 'Código de 6 dígitos',
            sugerencia: '123456',
            controlador: _otpCtrl,
            tipoTeclado: TextInputType.number,
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            maximoCaracteres: 6,
            formateadores: [FilteringTextInputFormatter.digitsOnly],
            validador: ValidadoresFormulario.validarCodigoOtp,
            alEnviar: (_) => _finalizarRegistro(),
            sufijo: TextButton(
              onPressed:
                  (_cargando || _reenviandoOtp) ? null : _reenviarCodigo,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _reenviandoOtp ? 'Enviando...' : 'Reenviar',
                style: GoogleFonts.barlow(
                  color: const Color(0xFF60A5FA),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _BotonMinimalistaPasajero(
            etiqueta: 'Crear cuenta',
            cargando: _cargando,
            alPresionar: _finalizarRegistro,
          ),
        ],
      ),
    );
  }
}

class _PildoraSuperiorDiscreta extends StatelessWidget {
  const _PildoraSuperiorDiscreta({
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

/// Campo de texto minimalista con línea inferior translúcida y sin cajas pesadas.
class _CampoLineaMinimalista extends StatelessWidget {
  const _CampoLineaMinimalista({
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
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: etiqueta,
        hintText: sugerencia,
        counterText: '',
        isDense: true,
        filled: false,
        contentPadding: const EdgeInsets.only(top: 5, bottom: 9),
        labelStyle: GoogleFonts.barlow(
          color: const Color(0xFFCBD5E1).withValues(alpha: 0.78),
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
        ),
        floatingLabelStyle: GoogleFonts.barlow(
          color: const Color(0xFF93C5FD),
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: GoogleFonts.barlow(
          color: const Color(0xFF94A3B8).withValues(alpha: 0.50),
          fontSize: 14,
        ),
        errorStyle: GoogleFonts.barlow(
          color: const Color(0xFFFCA5A5),
          fontSize: 12,
          height: 1.2,
        ),
        errorMaxLines: 2,
        suffixIcon: sufijo,
        suffixIconConstraints: const BoxConstraints(minHeight: 30),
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

class _BotonMinimalistaPasajero extends StatefulWidget {
  const _BotonMinimalistaPasajero({
    required this.etiqueta,
    required this.cargando,
    required this.alPresionar,
  });

  final String etiqueta;
  final bool cargando;
  final VoidCallback alPresionar;

  @override
  State<_BotonMinimalistaPasajero> createState() =>
      _BotonMinimalistaPasajeroState();
}

class _BotonMinimalistaPasajeroState extends State<_BotonMinimalistaPasajero> {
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

class _AvisoMinimalista extends StatelessWidget {
  const _AvisoMinimalista({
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
