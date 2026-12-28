/// Búsqueda tolerante: ignora mayúsculas y tildes ("unicentro" = "Únicentro").
abstract final class TextoBusqueda {
  static const _conTilde = 'áéíóúüñ';
  static const _sinTilde = 'aeiouun';

  static String normalizar(String texto) {
    final salida = StringBuffer();
    for (final letra in texto.trim().toLowerCase().split('')) {
      final i = _conTilde.indexOf(letra);
      salida.write(i == -1 ? letra : _sinTilde[i]);
    }
    return salida.toString();
  }

  /// `true` si alguno de los [campos] contiene la [consulta] (o si está vacía).
  static bool coincide(String consulta, Iterable<String> campos) {
    final buscado = normalizar(consulta);
    return buscado.isEmpty ||
        campos.any((c) => normalizar(c).contains(buscado));
  }
}
