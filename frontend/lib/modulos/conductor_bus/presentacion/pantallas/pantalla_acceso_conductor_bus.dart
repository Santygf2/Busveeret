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
import '../widgets/componentes_acceso_cabina.dart';

/// Pantalla minimalista de acceso para Conductor de Bus dentro de la cabina:
/// enlaza sin saltos con el fotograma final de `conductor_bus_registro.mp4`,
/// conserva despejada la cabina del conductor en la parte superior y despliega
/// de forma escalonada el formulario translúcido (cédula + código de empresa)
/// sobre el piso libre inferior.
class PantallaAccesoConductorBus extends ConsumerStatefulWidget {
  const PantallaAccesoConductorBus({super.key});

  @override
  ConsumerState<PantallaAccesoConductorBus> createState() =>
      _PantallaAccesoConductorBusState();
}

class _PantallaAccesoConductorBusState
    extends ConsumerState<PantallaAccesoConductorBus>
    with SingleTickerProviderStateMixin {
  final _llaveFormulario = GlobalKey<FormState>();
  final _cedulaCtrl = TextEditingController();
  final _codigoEmpresaCtrl = TextEditingController();

  late final AnimationController _controladorEntrada;
  late final Animation<double> _opacidadVeloYBarra;
  late final Animation<double> _opacidadTarjeta;
  late final Animation<Offset> _desplazamientoTarjeta;

  bool _cargando = false;
  String? _errorFormulario;

  @override
  void initState() {
    super.initState();
    _controladorEntrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _opacidadVeloYBarra = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.0, 0.36, curve: Curves.easeOut),
    );
    _opacidadTarjeta = CurvedAnimation(
      parent: _controladorEntrada,
      curve: const Interval(0.08, 0.48, curve: Curves.easeOut),
    );
    _desplazamientoTarjeta =
        Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controladorEntrada,
            curve: const Interval(0.08, 0.54, curve: Curves.easeOutQuart),
          ),
        );
    _controladorEntrada.forward();
  }

  @override
  void dispose() {
    _controladorEntrada.dispose();
    _cedulaCtrl.dispose();
    _codigoEmpresaCtrl.dispose();
    super.dispose();
  }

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
    final desplazamiento =
        Tween<Offset>(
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
      child: SlideTransition(position: desplazamiento, child: child),
    );
  }

  Future<void> _ingresarACabina() async {
    if (!(_llaveFormulario.currentState?.validate() ?? false)) return;

    setState(() {
      _cargando = true;
      _errorFormulario = null;
    });

    try {
      final sesion = await ref
          .read(proveedorSesion.notifier)
          .iniciarSesionConductorBus(
            cedula: _cedulaCtrl.text,
            codigoEmpresa: _codigoEmpresaCtrl.text,
          );
      if (!mounted) return;
      if (sesion.rolActivo == RolUsuario.conductorBus) {
        context.go(RutasApp.panelConductorBus);
      } else {
        context.go(RutasApp.panelPasajero);
      }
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
    return Scaffold(
      backgroundColor: const Color(0xFF040B16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Fotograma final exacto de `conductor_bus_registro.mp4` (encuadre idéntico)
          Image.asset(
            'assets/imagenes/transicion_conductor_bus/frame_47.webp',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            gaplessPlayback: true,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) => const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF0A1D37), Color(0xFF040B16)],
                ),
              ),
            ),
          ),

          // 2. Suavizado inferior sutil para contraste sin oscurecer la cabina superior
          IgnorePointer(
            child: FadeTransition(
              opacity: _opacidadVeloYBarra,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.50, 0.72, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.22),
                      Colors.transparent,
                      const Color(0xFF040B16).withValues(alpha: 0.42),
                      const Color(0xFF040B16).withValues(alpha: 0.78),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Barra superior discreta y tarjeta translúcida entrando suavemente abajo
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: LayoutBuilder(
                  builder: (context, innerConstraints) {
                    final separacionEscena = (innerConstraints.maxHeight * 0.34)
                        .clamp(24.0, 280.0);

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
                                      PildoraCabinaDiscreta(
                                        alPresionar: _cargando
                                            ? null
                                            : () {
                                                HapticFeedback.selectionClick();
                                                context.go(RutasApp.splash);
                                              },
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
                                      PildoraCabinaDiscreta(
                                        child: Text(
                                          'Conductor bus',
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
                                            borderRadius: BorderRadius.circular(
                                              24,
                                            ),
                                            color: const Color(0xFF071326)
                                                .withValues(alpha: 0.70),
                                            border: Border.all(
                                              color: const Color(0xFF7DD3FC)
                                                  .withValues(alpha: 0.24),
                                              width: 1,
                                            ),
                                          ),
                                          child: Form(
                                            key: _llaveFormulario,
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                _envolverEntradaEscalonada(
                                                  inicio: 0.16,
                                                  fin: 0.54,
                                                  desplazamientoY: 0.08,
                                                  child:
                                                      const EncabezadoAccesoCabina(),
                                                ),

                                                if (_errorFormulario !=
                                                    null) ...[
                                                  const SizedBox(height: 12),
                                                  AvisoErrorAccesoCabina(
                                                    mensaje: _errorFormulario!,
                                                  ),
                                                ],

                                                const SizedBox(height: 16),

                                                _envolverEntradaEscalonada(
                                                  inicio: 0.26,
                                                  fin: 0.66,
                                                  child: CampoCabinaMinimalista(
                                                    etiqueta:
                                                        'Número de cédula',
                                                    sugerencia: '1020304050',
                                                    controlador: _cedulaCtrl,
                                                    tipoTeclado:
                                                        TextInputType.number,
                                                    habilitado: !_cargando,
                                                    validador:
                                                        ValidadoresFormulario
                                                            .validarCedula,
                                                  ),
                                                ),
                                                const SizedBox(height: 14),
                                                _envolverEntradaEscalonada(
                                                  inicio: 0.40,
                                                  fin: 0.78,
                                                  child: CampoCabinaMinimalista(
                                                    etiqueta: 'Código único de empresa',
                                                    sugerencia: 'BUS-A1B2C3',
                                                    controlador:
                                                        _codigoEmpresaCtrl,
                                                    tipoTeclado:
                                                        TextInputType.text,
                                                    accionTeclado:
                                                        TextInputAction.done,
                                                    habilitado: !_cargando,
                                                    validador:
                                                        ValidadoresFormulario
                                                            .validarCodigoEmpresa,
                                                    alEnviar: (_) =>
                                                        _ingresarACabina(),
                                                  ),
                                                ),
                                                const SizedBox(height: 20),
                                                _envolverEntradaEscalonada(
                                                  inicio: 0.56,
                                                  fin: 0.94,
                                                  desplazamientoY: 0.14,
                                                  child: BotonCabinaBus(
                                                    etiqueta:
                                                        'Ingresar a cabina',
                                                    cargando: _cargando,
                                                    alPresionar:
                                                        _ingresarACabina,
                                                  ),
                                                ),
                                                const SizedBox(height: 14),
                                                _envolverEntradaEscalonada(
                                                  inicio: 0.70,
                                                  fin: 1.0,
                                                  desplazamientoY: 0.08,
                                                  child: EnlaceOtrosAccesos(
                                                    alPresionar: _cargando
                                                        ? null
                                                        : () => context.go(
                                                            RutasApp.acceso,
                                                          ),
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
}
