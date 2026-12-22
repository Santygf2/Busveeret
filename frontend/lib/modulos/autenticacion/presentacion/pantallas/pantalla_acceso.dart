import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../app/tema/tema_busveeret.dart';
import '../../../../nucleo/configuracion/configuracion_entorno.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/barra_segmentada_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/logo_animado_busveeret.dart';
import '../../estado/controlador_sesion.dart';
import '../../modelos/modelos_autenticacion.dart';
import '../widgets/botones_oauth_busveeret.dart';
import '../widgets/campo_otp_con_envio.dart';

/// Perfiles de inicio de sesión disponibles en la pantalla unificada de acceso.
///
/// Los registros de **Pasajero**, **Conductor Particular** y **Empresa**, así
/// como el acceso de cabina de **Conductor Bus**, viven únicamente en sus
/// pantallas dedicadas dentro de cada módulo para evitar plantillas repetidas.
enum PerfilAcceso {
  pasajero,
  empresa,
}

/// Pantalla unificada de inicio de sesión para cuentas ya registradas:
/// - Pasajero / Conductor Particular / SuperAdmin (correo + contraseña u OAuth).
/// - Empresa de Bus (correo corporativo + contraseña + OTP obligatorio u OAuth).
class PantallaAcceso extends ConsumerStatefulWidget {
  const PantallaAcceso({
    super.key,
    this.perfilInicial = PerfilAcceso.pasajero,
  });

  final PerfilAcceso perfilInicial;

  @override
  ConsumerState<PantallaAcceso> createState() => _PantallaAccesoState();
}

class _PantallaAccesoState extends ConsumerState<PantallaAcceso> {
  late PerfilAcceso _perfilActivo;

  final _llaveFormularioPasajero = GlobalKey<FormState>();
  final _llaveFormularioEmpresa = GlobalKey<FormState>();

  // Controladores Pasajero / Particular (también admite acceso SuperAdmin)
  final _correoPasajeroCtrl = TextEditingController();
  final _contrasenaPasajeroCtrl = TextEditingController();

  // Controladores Empresa de Bus
  final _correoEmpresaCtrl = TextEditingController();
  final _contrasenaEmpresaCtrl = TextEditingController();
  final _otpEmpresaCtrl = TextEditingController();

  bool _cargando = false;
  bool _enviandoOtp = false;
  String? _errorFormulario;
  String? _confirmacionOtp;

  @override
  void initState() {
    super.initState();
    _perfilActivo = widget.perfilInicial;
  }

  @override
  void dispose() {
    _correoPasajeroCtrl.dispose();
    _contrasenaPasajeroCtrl.dispose();
    _correoEmpresaCtrl.dispose();
    _contrasenaEmpresaCtrl.dispose();
    _otpEmpresaCtrl.dispose();
    super.dispose();
  }

  void _cambiarPerfil(PerfilAcceso nuevoPerfil) {
    if (nuevoPerfil == _perfilActivo) return;
    setState(() {
      _perfilActivo = nuevoPerfil;
      _errorFormulario = null;
      _confirmacionOtp = null;
    });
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

  Future<void> _solicitarOtp(TextEditingController controladorCorreo) async {
    final errorCorreo =
        ValidadoresFormulario.validarCorreo(controladorCorreo.text);
    if (errorCorreo != null) {
      setState(() => _errorFormulario = errorCorreo);
      return;
    }

    setState(() {
      _enviandoOtp = true;
      _errorFormulario = null;
      _confirmacionOtp = null;
    });

    try {
      final respuesta = await ref.read(proveedorSesion.notifier).solicitarOtp(
            correo: controladorCorreo.text,
          );
      if (!mounted) return;
      final sufijoDemo = respuesta.codigoDemo != null
          ? ' Código de prueba: ${respuesta.codigoDemo}.'
          : '';
      setState(() {
        _confirmacionOtp = '${respuesta.mensaje}$sufijoDemo';
      });
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _errorFormulario = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _enviandoOtp = false);
      }
    }
  }

  Future<void> _enviarPasajero() async {
    if (!(_llaveFormularioPasajero.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final sesion = await ref
          .read(proveedorSesion.notifier)
          .iniciarSesionCorreo(
            correo: _correoPasajeroCtrl.text,
            contrasena: _contrasenaPasajeroCtrl.text,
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

  Future<void> _enviarEmpresa() async {
    if (!(_llaveFormularioEmpresa.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final sesion =
          await ref.read(proveedorSesion.notifier).iniciarSesionCorreo(
                correo: _correoEmpresaCtrl.text,
                contrasena: _contrasenaEmpresaCtrl.text,
                codigoOtp: _otpEmpresaCtrl.text,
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

  Future<void> _ingresarConOAuth(
    ProveedorOAuth proveedor, {
    required bool esEmpresa,
  }) async {
    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final tokenSimulado = esEmpresa
          ? 'oauth-${proveedor.valorApi}-empresa'
          : 'oauth-${proveedor.valorApi}-pasajero';
      final sesion =
          await ref.read(proveedorSesion.notifier).iniciarSesionOAuth(
                proveedor: proveedor,
                tokenId: tokenSimulado,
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

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TemaBusveeret.cabinaOscura,
      child: Builder(
        builder: (context) {
          final tema = Theme.of(context);
          return Scaffold(
            backgroundColor: ColoresBusveeret.asfalto,
            body: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    ColoresBusveeret.asfalto,
                    ColoresBusveeret.asfaltoDegradado,
                  ],
                ),
              ),
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _cargando
                                  ? null
                                  : () => context.go(RutasApp.splash),
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 18,
                              ),
                              label: const Text('Inicio'),
                            ),
                          ),
                          const Center(
                            child: LogoAnimadoBusveeret(
                              tamano: 76,
                              animado: false,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'BusVeeret',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.displaySmall?.copyWith(
                              color: ColoresBusveeret.tintaClara,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _tituloPorPerfil(),
                            textAlign: TextAlign.center,
                            style: tema.textTheme.titleMedium?.copyWith(
                              color: ColoresBusveeret.rutaCianCabina,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _subtituloPorPerfil(),
                            textAlign: TextAlign.center,
                            style: tema.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: ColoresBusveeret.superficieCabina,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: ColoresBusveeret.bordeCabina,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                BarraSegmentadaBusveeret<PerfilAcceso>(
                                  opciones: const [
                                    OpcionSegmentada(
                                      valor: PerfilAcceso.pasajero,
                                      etiqueta: 'Pasajero',
                                    ),
                                    OpcionSegmentada(
                                      valor: PerfilAcceso.empresa,
                                      etiqueta: 'Empresa',
                                    ),
                                  ],
                                  valorSeleccionado: _perfilActivo,
                                  alSeleccionar: _cambiarPerfil,
                                ),
                                const SizedBox(height: 20),
                                const Divider(),
                                const SizedBox(height: 18),
                                if (_errorFormulario != null) ...[
                                  _BannerErrorAcceso(
                                    mensaje: _errorFormulario!,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                _construirFormularioActivo(context),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '¿Eres conductor de bus? ',
                                style: tema.textTheme.bodyMedium,
                              ),
                              TextButton(
                                onPressed: _cargando
                                    ? null
                                    : () => context.go(
                                          RutasApp.accesoConductorBus,
                                        ),
                                child: Text(
                                  'Ingresar a cabina',
                                  style: tema.textTheme.labelLarge?.copyWith(
                                    color: ColoresBusveeret.rutaCianCabina,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _tituloPorPerfil() {
    switch (_perfilActivo) {
      case PerfilAcceso.pasajero:
        return 'Ingresa a tu ruta';
      case PerfilAcceso.empresa:
        return 'Acceso para empresas de bus';
    }
  }

  String _subtituloPorPerfil() {
    switch (_perfilActivo) {
      case PerfilAcceso.pasajero:
        return 'Viaja en bus o en vehículo particular desde una misma cuenta.';
      case PerfilAcceso.empresa:
        return 'Administra tu flota, turnos y suscripción con verificación OTP obligatoria.';
    }
  }

  Widget _construirFormularioActivo(BuildContext context) {
    switch (_perfilActivo) {
      case PerfilAcceso.pasajero:
        return _construirFormularioPasajero(context);
      case PerfilAcceso.empresa:
        return _construirFormularioEmpresa(context);
    }
  }

  Widget _construirFormularioPasajero(BuildContext context) {
    final tema = Theme.of(context);

    return Form(
      key: _llaveFormularioPasajero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoEntradaBusveeret(
            etiqueta: 'Correo electrónico',
            controlador: _correoPasajeroCtrl,
            textoSugerencia: 'camila@busveeret.co',
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarCorreo,
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'Contraseña',
            controlador: _contrasenaPasajeroCtrl,
            textoSugerencia: 'Tu contraseña',
            esContrasena: true,
            accionTeclado: TextInputAction.done,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaAcceso,
            alEnviar: (_) => _enviarPasajero(),
          ),
          const SizedBox(height: 22),
          BotonAccionBusveeret(
            etiqueta: 'Entrar como pasajero',
            cargando: _cargando,
            alPresionar: _enviarPasajero,
          ),
          const SizedBox(height: 22),
          BotonesOAuthBusveeret(
            cargando: _cargando,
            alSeleccionarProveedor: (proveedor) => _ingresarConOAuth(
              proveedor,
              esEmpresa: false,
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '¿Aún no tienes cuenta? ',
                style: tema.textTheme.bodyMedium,
              ),
              TextButton(
                onPressed:
                    _cargando ? null : () => context.go(RutasApp.registroPasajero),
                child: const Text('Crear cuenta'),
              ),
            ],
          ),
          if (ConfiguracionEntorno.usarModoSimulado) ...[
            const SizedBox(height: 10),
            Text(
              'Demo local: camila@busveeret.co / ClaveSegura2026! (o superadmin@busveeret.co / SuperAdmin2026!).',
              style: tema.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirFormularioEmpresa(BuildContext context) {
    final tema = Theme.of(context);

    return Form(
      key: _llaveFormularioEmpresa,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoEntradaBusveeret(
            etiqueta: 'Correo corporativo',
            controlador: _correoEmpresaCtrl,
            textoSugerencia: 'admin@transvalle.co',
            tipoTeclado: TextInputType.emailAddress,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarCorreo,
          ),
          const SizedBox(height: 14),
          CampoEntradaBusveeret(
            etiqueta: 'Contraseña',
            controlador: _contrasenaEmpresaCtrl,
            textoSugerencia: 'Tu contraseña empresarial',
            esContrasena: true,
            habilitado: !_cargando,
            validador: ValidadoresFormulario.validarContrasenaAcceso,
          ),
          const SizedBox(height: 14),
          CampoOtpConEnvio(
            etiqueta: 'Código OTP corporativo',
            controlador: _otpEmpresaCtrl,
            enviandoOtp: _enviandoOtp,
            habilitado: !_cargando,
            mensajeConfirmacion: _confirmacionOtp,
            alSolicitarOtp: () => _solicitarOtp(_correoEmpresaCtrl),
          ),
          const SizedBox(height: 22),
          BotonAccionBusveeret(
            etiqueta: 'Entrar al panel empresarial',
            cargando: _cargando,
            alPresionar: _enviarEmpresa,
          ),
          const SizedBox(height: 20),
          BotonesOAuthBusveeret(
            cargando: _cargando,
            alSeleccionarProveedor: (proveedor) => _ingresarConOAuth(
              proveedor,
              esEmpresa: true,
            ),
          ),
          const SizedBox(height: 22),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '¿Aún no registras tu empresa de transporte?',
                  style: tema.textTheme.bodyMedium,
                ),
              ),
              TextButton(
                onPressed: _cargando
                    ? null
                    : () => context.push(RutasApp.registroEmpresa),
                child: Text(
                  'Registrar empresa',
                  style: tema.textTheme.labelLarge?.copyWith(
                    color: tema.colorScheme.primary,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          if (ConfiguracionEntorno.usarModoSimulado) ...[
            const SizedBox(height: 6),
            Text(
              'Demo local: admin@transvalle.co / EmpresaSegura2026! con OTP 123456.',
              style: tema.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _BannerErrorAcceso extends StatelessWidget {
  const _BannerErrorAcceso({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: esOscuro
            ? ColoresBusveeret.alertaRojaCabina.withValues(alpha: 0.14)
            : ColoresBusveeret.alertaRojaFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: esOscuro
              ? ColoresBusveeret.alertaRojaCabina.withValues(alpha: 0.5)
              : ColoresBusveeret.alertaRoja.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 19,
            color: esOscuro
                ? ColoresBusveeret.alertaRojaCabina
                : ColoresBusveeret.alertaRoja,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mensaje,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: esOscuro
                    ? ColoresBusveeret.tintaClara
                    : ColoresBusveeret.alertaRoja,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
