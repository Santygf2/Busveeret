import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/dominio/pulso_ruta.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/pulso_rutas.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

final _ahora = DateTime(2026, 12, 23, 14);

// Recta de sur a norte de unos 11,1 km: 0,001 grados son unos 111 m.
const _linea = [
  CoordenadaGeo(latitud: 3.40, longitud: -76.53),
  CoordenadaGeo(latitud: 3.50, longitud: -76.53),
];

RutaBus _ruta([String id = 'r1', List<CoordenadaGeo> linea = _linea]) =>
    RutaBus(
      id: id,
      empresaId: 'e1',
      nombre: 'Ruta $id - Expreso',
      origen: 'Univalle',
      destino: 'Menga',
      tarifaCop: 2900,
      geometria: linea,
      geometriaVigente: linea,
      duracionEstimadaMin: 40,
      usaParadas: false,
    );

ViajeBusActivo _bus(
  String id,
  double latitud, {
  double rumbo = 0,
  double longitud = -76.53,
  String ruta = 'r1',
  Duration antiguedad = Duration.zero,
}) => ViajeBusActivo(
  id: id,
  rutaId: ruta,
  empresaId: 'e1',
  conductorId: 'c-$id',
  latitud: latitud,
  longitud: longitud,
  velocidadKmh: 30,
  rumboGrados: rumbo,
  estado: 'en_curso',
  iniciadoEn: _ahora,
  finTurnoEn: _ahora.add(const Duration(hours: 3)),
  ultimaActualizacion: _ahora.subtract(antiguedad),
);

PulsoRuta _leer(List<ViajeBusActivo> viajes) =>
    PulsoRuta.leer(_ruta(), viajes, sinSenal: (_) => false)!;

Widget _app(
  List<ViajeBusActivo> viajes, {
  List<RutaBus>? rutas,
  ValueChanged<String>? alSeleccionar,
}) => MaterialApp(
  theme: TemaBusveeret.cabinaOscura,
  home: Scaffold(
    body: SingleChildScrollView(
      child: PulsoRutas(
        viajes: viajes,
        rutas: rutas ?? [_ruta()],
        conductores: const [
          ConductorBus(
            id: 'c-a',
            empresaId: 'e1',
            cedula: '1',
            nombre: 'Jairo Ramírez',
            horariosTurno: [],
          ),
          ConductorBus(
            id: 'c-b',
            empresaId: 'e1',
            cedula: '2',
            nombre: 'Luz Ocampo',
            horariosTurno: [],
          ),
        ],
        ahora: _ahora,
        alSeleccionar: alSeleccionar ?? (_) {},
      ),
    ),
  ),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Lectura del pulso', () {
    test('ubica los buses y mide el mayor hueco', () {
      final pulso = _leer([_bus('b', 3.47), _bus('a', 3.42)]);
      expect(pulso.buses.map((b) => b.viaje.id), ['a', 'b']);
      expect(pulso.buses.first.avance, closeTo(0.2, 0.001));
      expect(pulso.mayorSeparacion, closeTo(5560, 20));
      expect(pulso.requiereAtencion, isFalse);
    });

    test('avisa de dos buses pegados e indica cuál va atrás', () {
      final ida = _leer([_bus('a', 3.450), _bus('b', 3.452)]);
      expect(ida.pegados.single.atras.viaje.id, 'a');
      expect(ida.pegados.single.metros, closeTo(222, 5));

      final vuelta = _leer([
        _bus('a', 3.450, rumbo: 180),
        _bus('b', 3.452, rumbo: 180),
      ]);
      expect(vuelta.pegados.single.atras.viaje.id, 'b');
    });

    test(
      'cruzarse en sentidos opuestos o esperar en la terminal es normal',
      () {
        expect(
          _leer([_bus('a', 3.45), _bus('b', 3.451, rumbo: 180)]).pegados,
          isEmpty,
        );
        expect(_leer([_bus('a', 3.4), _bus('b', 3.4005)]).pegados, isEmpty);
        expect(_leer([_bus('a', 3.4995), _bus('b', 3.5)]).pegados, isEmpty);
      },
    );

    test('detecta el bus lejos del recorrido y no lo cuenta como pegado', () {
      final pulso = _leer([_bus('a', 3.45), _bus('b', 3.45, longitud: -76.52)]);
      expect(pulso.fueraDeRuta.single.viaje.id, 'b');
      expect(pulso.pegados, isEmpty);
    });

    test('un bus sin señal no genera avisos con una posición vieja', () {
      final pulso = PulsoRuta.leer(_ruta(), [
        _bus('a', 3.45),
        _bus('b', 3.451),
      ], sinSenal: (v) => v.id == 'b')!;
      expect(pulso.requiereAtencion, isFalse);
    });

    test('ignora rutas sin trazado y pone primero las que piden atención', () {
      final pulsos = PulsoRuta.deLaFlota(
        [_ruta('r0', const []), _ruta('r1'), _ruta('r2')],
        [
          _bus('x', 3.45, ruta: 'r0'),
          _bus('y', 3.45),
          _bus('a', 3.45, ruta: 'r2'),
          _bus('b', 3.451, ruta: 'r2'),
        ],
        sinSenal: (_) => false,
      );
      expect(pulsos.map((p) => p.ruta.id), ['r2', 'r1']);
    });
  });

  testWidgets('muestra el aviso con nombres y permite tocar un bus', (
    tester,
  ) async {
    String? tocado;
    await tester.pumpWidget(
      _app([
        _bus('a', 3.450),
        _bus('b', 3.452),
      ], alSeleccionar: (id) => tocado = id),
    );
    expect(find.text('Jairo va a 220 m de Luz: van pegados.'), findsOneWidget);
    await tester.tap(
      find.bySemanticsLabel(RegExp('Bus de Luz, 52 por ciento')),
    );
    expect(tocado, 'b');
  });

  testWidgets('el resumen de la ruta usa todo el ancho libre', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app([_bus('a', 3.41), _bus('b', 3.45), _bus('c', 3.452)]),
    );
    final encabezado = find.textContaining('mayor hueco');
    expect(encabezado, findsOneWidget);
    // Antes solo tenía la mitad de la tarjeta y "km" saltaba de línea.
    expect(tester.getSize(encabezado).width, greaterThan(190));
  });

  testWidgets('el bus se desliza hasta su nueva posición', (tester) async {
    double x() =>
        tester.getCenter(find.bySemanticsLabel(RegExp('Bus de Jairo'))).dx;
    await tester.pumpWidget(_app([_bus('a', 3.41)]));
    final inicio = x();
    await tester.pumpWidget(_app([_bus('a', 3.49)]));
    await tester.pump(const Duration(milliseconds: 450));
    final medio = x();
    await tester.pumpAndSettle();
    expect(medio, greaterThan(inicio));
    expect(x(), greaterThan(medio));
  });

  testWidgets('con muchas rutas muestra tres y el resto al pedirlo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        [for (var i = 0; i < 12; i++) _bus('v$i', 3.45, ruta: 'r$i')],
        rutas: [for (var i = 0; i < 12; i++) _ruta('r$i')],
      ),
    );
    expect(find.text('Univalle'), findsNWidgets(3));
    await tester.tap(find.text('Ver las 12 rutas'));
    await tester.pumpAndSettle();
    expect(find.text('Univalle'), findsNWidgets(12));
  });
}
