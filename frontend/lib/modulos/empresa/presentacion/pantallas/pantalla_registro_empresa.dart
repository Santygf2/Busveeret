import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/rutas/rutas_app.dart';
import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../autenticacion/estado/controlador_sesion.dart';

/// Formulario de registro corporativo para Empresas de Bus.
///
/// Genera el `codigo_empresa` único irrepetible y deja la empresa en estado
/// `pendiente_pago` lista para el checkout Wompi (tarea 4.4).
class PantallaRegistroEmpresa extends ConsumerStatefulWidget {
  const PantallaRegistroEmpresa({super.key});

  @override
  ConsumerState<PantallaRegistroEmpresa> createState() =>
      _PantallaRegistroEmpresaState();
}

class _PantallaRegistroEmpresaState
    extends ConsumerState<PantallaRegistroEmpresa> {
  final _llaveFormulario = GlobalKey<FormState>();

  final _razonSocialCtrl = TextEditingController();
  final _nitCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController(text: '+57');
  final _direccionCtrl = TextEditingController();
  final _contrasenaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();

  bool _cargando = false;
  String? _error;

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

  Future<void> _registrarEmpresa() async {
    if (!(_llaveFormulario.currentState?.validate() ?? false)) return;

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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver al acceso',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Registro de empresa'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Form(
                key: _llaveFormulario,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const EncabezadoMarcaBusveeret(),
                    const SizedBox(height: 22),
                    Text(
                      'Registra tu empresa de bus',
                      style: tema.textTheme.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Al completar el registro obtendrás tu código único corporativo para vincular a tus conductores y activar la suscripción en Wompi.',
                      style: tema.textTheme.bodyLarge?.copyWith(
                        color: tema.textTheme.bodyMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 20),
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ColoresBusveeret.alertaRojaFondo,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: ColoresBusveeret.alertaRoja
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: ColoresBusveeret.alertaRoja,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    CampoEntradaBusveeret(
                      etiqueta: 'Razón social',
                      controlador: _razonSocialCtrl,
                      textoSugerencia: 'Transportes del Valle S.A.S.',
                      habilitado: !_cargando,
                      validador: (v) =>
                          ValidadoresFormulario.validarTextoRequerido(
                        v,
                        etiqueta: 'la razón social',
                      ),
                    ),
                    const SizedBox(height: 14),
                    CampoEntradaBusveeret(
                      etiqueta: 'NIT',
                      controlador: _nitCtrl,
                      textoSugerencia: '900123456-7',
                      usarCifrasTabulares: true,
                      habilitado: !_cargando,
                      validador: ValidadoresFormulario.validarNit,
                    ),
                    const SizedBox(height: 14),
                    CampoEntradaBusveeret(
                      etiqueta: 'Correo corporativo',
                      controlador: _correoCtrl,
                      textoSugerencia: 'admin@tuempresa.co',
                      tipoTeclado: TextInputType.emailAddress,
                      habilitado: !_cargando,
                      validador: ValidadoresFormulario.validarCorreo,
                    ),
                    const SizedBox(height: 14),
                    CampoEntradaBusveeret(
                      etiqueta: 'Teléfono de contacto',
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
                      controlador: _direccionCtrl,
                      textoSugerencia: 'Calle 10 # 20-30, Cali',
                      habilitado: !_cargando,
                      validador: (v) =>
                          ValidadoresFormulario.validarTextoRequerido(
                        v,
                        etiqueta: 'la dirección',
                        minimo: 4,
                      ),
                    ),
                    const SizedBox(height: 14),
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
                      alEnviar: (_) => _registrarEmpresa(),
                    ),
                    const SizedBox(height: 24),
                    BotonAccionBusveeret(
                      etiqueta: 'Registrar empresa',
                      cargando: _cargando,
                      alPresionar: _registrarEmpresa,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
