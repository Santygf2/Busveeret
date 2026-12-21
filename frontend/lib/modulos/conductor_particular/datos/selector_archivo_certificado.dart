import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../autenticacion/modelos/modelos_autenticacion.dart';

/// Puerto desacoplado para seleccionar un archivo de certificado desde el dispositivo.
abstract class SelectorArchivoCertificado {
  Future<ArchivoCertificadoLocal?> seleccionarArchivo(
    TipoCertificadoParticular tipo,
  );
}

/// Implementación real con `image_picker` (galería del dispositivo).
class SelectorArchivoImagePicker implements SelectorArchivoCertificado {
  SelectorArchivoImagePicker({ImagePicker? selector})
      : _selector = selector ?? ImagePicker();

  final ImagePicker _selector;

  @override
  Future<ArchivoCertificadoLocal?> seleccionarArchivo(
    TipoCertificadoParticular tipo,
  ) async {
    final archivo = await _selector.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (archivo == null) return null;
    final bytes = await archivo.readAsBytes();
    return ArchivoCertificadoLocal(
      tipo: tipo,
      nombreArchivo: archivo.name,
      bytes: bytes,
    );
  }
}

/// Proveedor del selector de archivos para certificados (sobrescribible en pruebas).
final proveedorSelectorArchivoCertificado =
    Provider<SelectorArchivoCertificado>((ref) {
  return SelectorArchivoImagePicker();
});
