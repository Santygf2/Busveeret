import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<ExcepcionApi> _error(int estado, String cuerpo) async {
  final cliente = ClienteApi(
    urlBase: 'http://prueba',
    clienteHttp: MockClient((_) async => http.Response(cuerpo, estado)),
  );
  try {
    await cliente.obtener('/x');
  } on ExcepcionApi catch (e) {
    return e;
  }
  throw StateError('Debía fallar');
}

void main() {
  test('muestra el motivo que envía el backend en "detalle"', () async {
    final error = await _error(
      409,
      '{"codigo":"NIT_DUPLICADO","detalle":"El NIT ya existe."}',
    );
    expect(error.mensaje, 'El NIT ya existe.');
    expect(error.codigoInterno, 'NIT_DUPLICADO');
  });

  test('sigue leyendo "detail" y "mensaje"', () async {
    expect((await _error(404, '{"detail":"No existe"}')).mensaje, 'No existe');
    expect((await _error(400, '{"mensaje":"Revisa"}')).mensaje, 'Revisa');
  });

  test('no muestra la lista técnica de una validación 422', () async {
    final error = await _error(422, '{"detail":[{"msg":"Field required"}]}');
    expect(error.mensaje, contains('Revisa los campos'));
  });

  test('sin motivo informa el código', () async {
    expect((await _error(500, '')).mensaje, contains('código 500'));
  });
}
