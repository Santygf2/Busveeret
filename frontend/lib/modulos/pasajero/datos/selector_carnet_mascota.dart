import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../particulares/modelos/modelos_particulares.dart';

/// Puerto desacoplado para seleccionar la fotografía del carnet de vacunas.
abstract class SelectorCarnetMascota {
  Future<FotoCarnetLocal?> seleccionarFotoCarnet();
}

/// Implementación real con `image_picker` (galería del dispositivo).
class SelectorCarnetImagePicker implements SelectorCarnetMascota {
  SelectorCarnetImagePicker({ImagePicker? selector})
      : _selector = selector ?? ImagePicker();

  final ImagePicker _selector;

  @override
  Future<FotoCarnetLocal?> seleccionarFotoCarnet() async {
    final archivo = await _selector.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (archivo == null) return null;
    final bytes = await archivo.readAsBytes();
    return FotoCarnetLocal(
      nombreArchivo: archivo.name,
      bytes: bytes,
    );
  }
}

/// Proveedor del selector de foto del carnet de vacunas (sobrescribible en pruebas).
final proveedorSelectorCarnetMascota = Provider<SelectorCarnetMascota>((ref) {
  return SelectorCarnetImagePicker();
});
