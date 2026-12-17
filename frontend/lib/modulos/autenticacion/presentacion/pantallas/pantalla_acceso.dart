import 'package:flutter/services.dart';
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
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../estado/controlador_sesion.dart';
import '../../modelos/modelos_autenticacion.dart';
import '../widgets/botones_oauth_busveeret.dart';
import '../widgets/campo_otp_con_envio.dart';

/// Perfiles de entrada visibles en la pantalla de acceso multi-rol.
enum PerfilAcceso {
  pasajero,
  empresa,
  conductorBus,
}

enum _ModoPasajero {
  iniciarSesion,
  crearCuenta,
}

/// Pantalla unificada de acceso multi-rol para Busveeret:
/// - Pasajero / Conductor Particular (correo + contraseña, registro con OTP, OAuth).
/// - Empresa de Bus (correo corporativo + contraseña + OTP obligatorio, OAuth y enlace a registro).
/// - Conductor de Bus (cabina oscura con cédula + código único de empresa).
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
  _ModoPasajero _modoPasajero = _ModoPasajero.iniciarSesion;

  final _llaveFormularioPasajero = GlobalKey<FormState>();
  final _llaveFormularioEmpresa = GlobalKey<FormState>();
  final _llaveFormularioConductorBus = GlobalKey<FormState>();

  // Controladores Pasajero / Particular (también admite acceso SuperAdmin)
  final _correoPasajeroCtrl = TextEditingController();
  final _contrasenaPasajeroCtrl = TextEditingController();
  final _nombrePasajeroCtrl = TextEditingController();
  final _confirmarContrasenaCtrl = TextEditingController();
  final _otpRegistroCtrl = TextEditingController();

  // Controladores Empresa de Bus
  final _correoEmpresaCtrl = TextEditingController();
  final _contrasenaEmpresaCtrl = TextEditingController();
  final _otpEmpresaCtrl = TextEditingController();

  // Controladores Conductor de Bus
  final _cedulaBusCtrl = TextEditingController();
  final _codigoEmpresaBusCtrl = TextEditingController();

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
    _nombrePasajeroCtrl.dispose();
    _confirmarContrasenaCtrl.dispose();
    _otpRegistroCtrl.dispose();
    _correoEmpresaCtrl.dispose();
    _contrasenaEmpresaCtrl.dispose();
    _otpEmpresaCtrl.dispose();
    _cedulaBusCtrl.dispose();
    _codigoEmpresaBusCtrl.dispose();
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
        context.go(pendientePago ? RutasApp.pagoWompiEmpresa : RutasApp.panelEmpresa);
      case RolUsuario.superadmin:
        context.go(RutasApp.panelSuperAdmin);
    }
  }

  Future<void> _solicitarOtp(TextEditingController controladorCorreo) async {
    final errorCorreo = ValidadoresFormulario.validarCorreo(controladorCorreo.text);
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
      final controlador = ref.read(proveedorSesion.notifier);
      final sesion = _modoPasajero == _ModoPasajero.iniciarSesion
          ? await controlador.iniciarSesionCorreo(
              correo: _correoPasajeroCtrl.text,
              contrasena: _contrasenaPasajeroCtrl.text,
            )
          : await controlador.registrarUsuario(
              correo: _correoPasajeroCtrl.text,
              contrasena: _contrasenaPasajeroCtrl.text,
              nombreCompleto: _nombrePasajeroCtrl.text,
              codigoOtp: _otpRegistroCtrl.text,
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
      final sesion = await ref.read(proveedorSesion.notifier).iniciarSesionCorreo(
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

  Future<void> _enviarConductorBus() async {
    if (!(_llaveFormularioConductorBus.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final sesion = await ref.read(proveedorSesion.notifier).iniciarSesionConductorBus(
            cedula: _cedulaBusCtrl.text,
            codigoEmpresa: _codigoEmpresaBusCtrl.text,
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
      final sesion = await ref.read(proveedorSesion.notifier).iniciarSesionOAuth(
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
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 22,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (ConfiguracionEntorno.usarModoSimulado)
                            const Align(
                              alignment: Alignment.centerRight,
                              child: InsigniaEstado(
                                texto: 'Entorno local',
                                tono: TonoInsigniaEstado.informativo,
                              ),
                            ),
                          const SizedBox(height: 12),
                          // Emblema oficial BusVeeret (paridad con LoginScreen.kt)
                          Center(
                            child: Container(
                              width: 88,
                              height: 88,
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: ColoresBusveeret.superficieCabina,
                                border: Border.all(
                                  color: ColoresBusveeret.rutaCianCabina,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: ColoresBusveeret.rutaCianCabina
                                        .withValues(alpha: 0.25),
                                    blurRadius: 22,
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/imagenes/busveeret_logo.png',
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.directions_bus_rounded,
                                    size: 40,
                                    color: ColoresBusveeret.rutaCianCabina,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'BusVeeret',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.displayMedium?.copyWith(
                              color: ColoresBusveeret.tintaClara,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _tituloPorPerfil(),
                            textAlign: TextAlign.center,
                            style: tema.textTheme.titleMedium?.copyWith(
                              color: ColoresBusveeret.rutaCianCabina,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _subtituloPorPerfil(),
                            textAlign: TextAlign.center,
                            style: tema.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: ColoresBusveeret.superficieCabina
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.10),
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
                                    OpcionSegmentada(
                                      valor: PerfilAcceso.conductorBus,
                                      etiqueta: 'Conductor bus',
                                    ),
                                  ],
                                  valorSeleccionado: _perfilActivo,
                                  alSeleccionar: _cambiarPerfil,
                                ),
                                const SizedBox(height: 20),
                                const Divider(),
                                const SizedBox(height: 18),
                                if (_errorFormulario != null) ...[
                                  _BannerErrorAcceso(mensaje: _errorFormulario!),
                                  const SizedBox(height: 16),
                                ],
                                _construirFormularioActivo(context),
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
          );
        },
      ),
    );
  }

  String _tituloPorPerfil() {
    switch (_perfilActivo) {
      case PerfilAcceso.pasajero:
        return _modoPasajero == _ModoPasajero.iniciarSesion
            ? 'Ingresa a tu ruta'
            : 'Crea tu cuenta Busveeret';
      case PerfilAcceso.empresa:
        return 'Acceso para empresas de bus';
      case PerfilAcceso.conductorBus:
        return 'Cabina de conductor';
    }
  }

  String _subtituloPorPerfil() {
    switch (_perfilActivo) {
      case PerfilAcceso.pasajero:
        return _modoPasajero == _ModoPasajero.iniciarSesion
            ? 'Viaja en bus o en vehículo particular desde una misma cuenta.'
            : 'Empiezas como pasajero y luego puedes postularte como conductor particular.';
      case PerfilAcceso.empresa:
        return 'Administra tu flota, turnos y suscripción con verificación OTP obligatoria.';
      case PerfilAcceso.conductorBus:
        return 'Ingresa solo con tu cédula y el código único entregado por tu empresa.';
    }
  }

  Widget _construirFormularioActivo(BuildContext context) {
    switch (_perfilActivo) {
      case PerfilAcceso.pasajero:
        return _construirFormularioPasajero(context);
      case PerfilAcceso.empresa:
        return _construirFormularioEmpresa(context);
      case PerfilAcceso.conductorBus:
        return _construirFormularioConductorBus(context);
    }
  }

  Widget _construirFormularioPasajero(BuildContext context) {
    final tema = Theme.of(context);
    final esRegistro = _modoPasajero == _ModoPasajero.crearCuenta;

    return Form(
      key: _llaveFormularioPasajero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _EnlaceModoTexto(
                texto: 'Iniciar sesión',
                activo: !esRegistro,
                alPresionar: () => setState(() {
                  _modoPasajero = _ModoPasajero.iniciarSesion;
                  _errorFormulario = null;
                  _confirmacionOtp = null;
                }),
              ),
              _EnlaceModoTexto(
                texto: 'Crear cuenta',
                activo: esRegistro,
                alPresionar: () => setState(() {
                  _modoPasajero = _ModoPasajero.crearCuenta;
                  _errorFormulario = null;
                  _confirmacionOtp = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (esRegistro) ...[
            CampoEntradaBusveeret(
              etiqueta: 'Nombre completo',
              controlador: _nombrePasajeroCtrl,
              textoSugerencia: 'Camila Pérez',
              tipoTeclado: TextInputType.name,
              habilitado: !_cargando,
              validador: (v) => ValidadoresFormulario.validarTextoRequerido(
                v,
                etiqueta: 'tu nombre completo',
              ),
            ),
            const SizedBox(height: 14),
          ],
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
            textoSugerencia: esRegistro ? 'Mínimo 8 caracteres' : 'Tu contraseña',
            esContrasena: true,
            accionTeclado: esRegistro ? TextInputAction.next : TextInputAction.done,
            habilitado: !_cargando,
            validador: esRegistro
                ? ValidadoresFormulario.validarContrasenaSegura
                : ValidadoresFormulario.validarContrasenaAcceso,
            alEnviar: esRegistro ? null : (_) => _enviarPasajero(),
          ),
          if (esRegistro) ...[
            const SizedBox(height: 14),
            CampoEntradaBusveeret(
              etiqueta: 'Confirmar contraseña',
              controlador: _confirmarContrasenaCtrl,
              textoSugerencia: 'Repite tu contraseña',
              esContrasena: true,
              habilitado: !_cargando,
              validador: (v) => ValidadoresFormulario.validarConfirmacionContrasena(
                v,
                _contrasenaPasajeroCtrl.text,
              ),
            ),
            const SizedBox(height: 14),
            CampoOtpConEnvio(
              controlador: _otpRegistroCtrl,
              enviandoOtp: _enviandoOtp,
              habilitado: !_cargando,
              mensajeConfirmacion: _confirmacionOtp,
              alSolicitarOtp: () => _solicitarOtp(_correoPasajeroCtrl),
            ),
          ],
          const SizedBox(height: 22),
          BotonAccionBusveeret(
            etiqueta: esRegistro ? 'Crear cuenta' : 'Entrar como pasajero',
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
          if (ConfiguracionEntorno.usarModoSimulado && !esRegistro) ...[
            const SizedBox(height: 18),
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

  Widget _construirFormularioConductorBus(BuildContext context) {
    final tema = Theme.of(context);

    return Form(
      key: _llaveFormularioConductorBus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoEntradaBusveeret(
            etiqueta: 'Número de cédula',
            controlador: _cedulaBusCtrl,
            textoSugerencia: '1020304050',
            tipoTeclado: TextInputType.number,
            usarCifrasTabulares: true,
            maximoCaracteres: 10,
            habilitado: !_cargando,
            formateadores: [FilteringTextInputFormatter.digitsOnly],
            validador: ValidadoresFormulario.validarCedula,
          ),
          const SizedBox(height: 16),
          CampoEntradaBusveeret(
            etiqueta: 'Código único de empresa',
            controlador: _codigoEmpresaBusCtrl,
            textoSugerencia: 'BUS-A1B2C3',
            accionTeclado: TextInputAction.done,
            usarCifrasTabulares: true,
            maximoCaracteres: 16,
            habilitado: !_cargando,
            formateadores: [_FormateadorMayusculas()],
            validador: ValidadoresFormulario.validarCodigoEmpresa,
            alEnviar: (_) => _enviarConductorBus(),
          ),
          const SizedBox(height: 24),
          BotonAccionBusveeret(
            etiqueta: 'Iniciar turno',
            icono: Icons.directions_bus_outlined,
            cargando: _cargando,
            alPresionar: _enviarConductorBus,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ColoresBusveeret.superficieCabina,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ColoresBusveeret.bordeCabina),
            ),
            child: Text(
              'Sin correo ni contraseña. Tu empresa debe mantener la suscripción activa en Wompi para habilitar tu acceso.',
              style: tema.textTheme.bodyMedium,
            ),
          ),
          if (ConfiguracionEntorno.usarModoSimulado) ...[
            const SizedBox(height: 14),
            Text(
              'Demo local: cédula 1020304050 y código BUS-A1B2C3 (activa). Prueba 1098765432 / BUS-PAGO01 para ver bloqueo por suscripción.',
              style: tema.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _EnlaceModoTexto extends StatelessWidget {
  const _EnlaceModoTexto({
    required this.texto,
    required this.activo,
    required this.alPresionar,
  });

  final String texto;
  final bool activo;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return GestureDetector(
      onTap: alPresionar,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            texto,
            style: tema.textTheme.titleMedium?.copyWith(
              color: activo
                  ? tema.colorScheme.onSurface
                  : tema.textTheme.bodyMedium?.color,
              fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 2.5,
            width: activo ? 36 : 0,
            decoration: BoxDecoration(
              color: tema.colorScheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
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

class _FormateadorMayusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
