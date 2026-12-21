import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/tema/colores_busveeret.dart';
import '../../../../nucleo/red/cliente_api.dart';
import '../../../../nucleo/validadores/validadores_formulario.dart';
import '../../../../nucleo/widgets/barra_segmentada_busveeret.dart';
import '../../../../nucleo/widgets/boton_accion_busveeret.dart';
import '../../../../nucleo/widgets/campo_entrada_busveeret.dart';
import '../../../../nucleo/widgets/encabezado_marca_busveeret.dart';
import '../../../../nucleo/widgets/insignia_estado.dart';
import '../../../particulares/datos/repositorio_particulares.dart';
import '../../datos/selector_carnet_mascota.dart';
import '../../../particulares/modelos/modelos_particulares.dart';

/// Formulario reutilizable de registro de mascota con foto obligatoria del carnet
/// de vacunas (Tarea 4.1). Se invoca desde el perfil o desde el flujo Particular.
class PantallaRegistroMascota extends ConsumerStatefulWidget {
  const PantallaRegistroMascota({super.key});

  @override
  ConsumerState<PantallaRegistroMascota> createState() =>
      _PantallaRegistroMascotaState();
}

class _PantallaRegistroMascotaState
    extends ConsumerState<PantallaRegistroMascota> {
  final _llaveFormulario = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _razaCtrl = TextEditingController();
  final _pesoCtrl = TextEditingController(text: '6');

  EspecieMascota _especie = EspecieMascota.perro;
  TamanoMascota _tamano = TamanoMascota.pequeno;
  FotoCarnetLocal? _fotoCarnet;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _razaCtrl.dispose();
    _pesoCtrl.dispose();
    super.dispose();
  }

  Future<void> _adjuntarCarnet() async {
    setState(() => _error = null);
    try {
      final foto = await ref
          .read(proveedorSelectorCarnetMascota)
          .seleccionarFotoCarnet();
      if (foto == null || !mounted) return;
      setState(() => _fotoCarnet = foto);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar la foto del carnet. Intenta de nuevo.';
      });
    }
  }

  Future<void> _guardarMascota() async {
    if (!(_llaveFormulario.currentState?.validate() ?? false)) return;
    if (_fotoCarnet == null) {
      setState(() {
        _error =
            'Adjunta la foto del carnet de vacunas vigente para registrar tu mascota.';
      });
      return;
    }

    final peso = double.tryParse(_pesoCtrl.text.replaceAll(',', '.')) ?? 0;
    if (peso <= 0) {
      setState(() => _error = 'Ingresa un peso válido en kilogramos.');
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });

    try {
      final mascota =
          await ref.read(proveedorRepositorioParticulares).registrarMascota(
                nombre: _nombreCtrl.text,
                especie: _especie,
                raza: _razaCtrl.text,
                tamano: _tamano,
                pesoKg: peso,
                fotoCarnet: _fotoCarnet!,
              );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${mascota.nombre} registrada correctamente.')),
      );
      context.pop(mascota);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Registrar mascota'),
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
                    const EncabezadoMarcaBusveeret(
                      accionDerecha: InsigniaEstado(
                        texto: 'Carnet obligatorio',
                        tono: TonoInsigniaEstado.informativo,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Perfil de tu mascota',
                      style: tema.textTheme.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Usamos estos datos y su carnet de vacunas para mostrarte solo vehículos particulares compatibles.',
                      style: tema.textTheme.bodyLarge?.copyWith(
                        color: tema.textTheme.bodyMedium?.color,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 18),
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: ColoresBusveeret.alertaRoja,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    CampoEntradaBusveeret(
                      etiqueta: 'Nombre de la mascota',
                      controlador: _nombreCtrl,
                      textoSugerencia: 'Luna',
                      habilitado: !_guardando,
                      validador: (v) =>
                          ValidadoresFormulario.validarTextoRequerido(
                        v,
                        etiqueta: 'el nombre de tu mascota',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Especie', style: tema.textTheme.labelLarge),
                    const SizedBox(height: 6),
                    BarraSegmentadaBusveeret<EspecieMascota>(
                      opciones: const [
                        OpcionSegmentada(
                          valor: EspecieMascota.perro,
                          etiqueta: 'Perro',
                        ),
                        OpcionSegmentada(
                          valor: EspecieMascota.gato,
                          etiqueta: 'Gato',
                        ),
                        OpcionSegmentada(
                          valor: EspecieMascota.otro,
                          etiqueta: 'Otro',
                        ),
                      ],
                      valorSeleccionado: _especie,
                      alSeleccionar: (v) => setState(() => _especie = v),
                    ),
                    const SizedBox(height: 14),
                    CampoEntradaBusveeret(
                      etiqueta: 'Raza',
                      controlador: _razaCtrl,
                      textoSugerencia: 'Criollo, Poodle, Siamés...',
                      habilitado: !_guardando,
                      validador: (v) =>
                          ValidadoresFormulario.validarTextoRequerido(
                        v,
                        etiqueta: 'la raza',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Tamaño', style: tema.textTheme.labelLarge),
                    const SizedBox(height: 6),
                    BarraSegmentadaBusveeret<TamanoMascota>(
                      opciones: const [
                        OpcionSegmentada(
                          valor: TamanoMascota.pequeno,
                          etiqueta: 'Pequeño',
                        ),
                        OpcionSegmentada(
                          valor: TamanoMascota.mediano,
                          etiqueta: 'Mediano',
                        ),
                        OpcionSegmentada(
                          valor: TamanoMascota.grande,
                          etiqueta: 'Grande',
                        ),
                      ],
                      valorSeleccionado: _tamano,
                      alSeleccionar: (v) => setState(() => _tamano = v),
                    ),
                    const SizedBox(height: 14),
                    CampoEntradaBusveeret(
                      etiqueta: 'Peso aproximado (kg)',
                      controlador: _pesoCtrl,
                      tipoTeclado:
                          const TextInputType.numberWithOptions(decimal: true),
                      usarCifrasTabulares: true,
                      habilitado: !_guardando,
                      formateadores: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tema.colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _fotoCarnet != null
                              ? ColoresBusveeret.operacionVerde
                              : tema.colorScheme.outline,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Foto del carnet de vacunas',
                                  style: tema.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _fotoCarnet != null
                                      ? _fotoCarnet!.nombreArchivo
                                      : 'Obligatoria para viajar en vehículos particulares.',
                                  style: tema.textTheme.bodyMedium?.copyWith(
                                    color: _fotoCarnet != null
                                        ? ColoresBusveeret.operacionVerde
                                        : tema.textTheme.bodyMedium?.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _guardando ? null : _adjuntarCarnet,
                            child: Text(
                              _fotoCarnet != null ? 'Cambiar' : 'Subir foto',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    BotonAccionBusveeret(
                      etiqueta: 'Guardar mascota',
                      icono: Icons.pets_rounded,
                      cargando: _guardando,
                      alPresionar: _guardarMascota,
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
