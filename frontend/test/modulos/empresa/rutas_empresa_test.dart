import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_rutas_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/geometria_ruta.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_desvio.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/hoja_ruta.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/widgets/trazado_ruta.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Como el backend: no acepta un desvío sin el recorrido alterno.
class _RutasEstrictas extends RepositorioRutasEmpresaSimulado {
  _RutasEstrictas({required super.flota});

  List<CoordenadaGeo>? recibido;
  List<ParadaBus>? paradasRecibidas;

  @override
  bool get exigeRecorridoAlterno => true;

  @override
  Future<RutaBus> configurarDesvio(
    RutaBus ruta, {
    required bool activo,
    String motivo = '',
    List<CoordenadaGeo>? recorridoAlterno,
    List<ParadaBus> paradasAlternas = const [],
  }) {
    recibido = recorridoAlterno;
    paradasRecibidas = paradasAlternas;
    return super.configurarDesvio(
      ruta,
      activo: activo,
      motivo: motivo,
      recorridoAlterno: recorridoAlterno,
      paradasAlternas: paradasAlternas,
    );
  }
}

Future<void> _abrirRutas(
  WidgetTester tester, {
  RepositorioFlotaBus? flota,
  RepositorioRutasEmpresa? rutas,
}) async {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        proveedorRepositorioFlotaBus.overrideWithValue(
          flota ?? RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
        ),
        if (rutas != null)
          proveedorRepositorioRutasEmpresa.overrideWithValue(rutas),
      ],
      child: MaterialApp(
        theme: TemaBusveeret.cabinaOscura,
        home: const PantallaDashboardEmpresa(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Rutas'));
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, Finder objetivo) async {
  await tester.ensureVisible(objetivo);
  await tester.pumpAndSettle();
  await tester.tap(objetivo);
  await tester.pumpAndSettle();
}

/// Toca el lienzo del editor en una posición relativa (0..1).
Future<void> _tocarLienzo(
  WidgetTester tester,
  double x,
  double y, {
  Type editor = EditorTrazadoRuta,
}) async {
  final lienzo = find.byType(editor);
  await tester.ensureVisible(lienzo);
  await tester.pumpAndSettle();
  final rect = tester.getRect(lienzo);
  await tester.tapAt(rect.topLeft + Offset(rect.width * x, rect.height * y));
  await tester.pumpAndSettle();
}

Finder _camposHoja() => find.descendant(
  of: find.byType(HojaRuta),
  matching: find.byType(TextFormField),
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Trazado de ruta', () {
    test('convertir a pantalla y volver conserva la coordenada', () {
      const marco = MarcoMapaRuta.cali;
      const tamano = Size(320, 320);
      const punto = CoordenadaGeo(latitud: 3.4516, longitud: -76.532);
      final ida = marco.aPantalla(punto, tamano);
      final vuelta = marco.aCoordenada(ida, tamano);
      expect(vuelta.latitud, closeTo(punto.latitud, 0.0001));
      expect(vuelta.longitud, closeTo(punto.longitud, 0.0001));
    });

    test('mide la longitud del recorrido en kilómetros', () {
      const trazado = [
        CoordenadaGeo(latitud: 3.40, longitud: -76.53),
        CoordenadaGeo(latitud: 3.41, longitud: -76.53),
      ];
      expect(MedidasTrazado.longitudKm(trazado), closeTo(1.11, 0.02));
      expect(MedidasTrazado.longitudTexto(trazado), '1,1 km');
    });
  });

  group('Empalme del desvío', () {
    const ruta = [
      CoordenadaGeo(latitud: 3.40, longitud: -76.53),
      CoordenadaGeo(latitud: 3.42, longitud: -76.53),
      CoordenadaGeo(latitud: 3.44, longitud: -76.53),
    ];
    const puntos = [
      CoordenadaGeo(latitud: 3.41, longitud: -76.5301),
      CoordenadaGeo(latitud: 3.42, longitud: -76.52),
      CoordenadaGeo(latitud: 3.43, longitud: -76.5299),
    ];

    test('conserva el resto de la ruta y ajusta salida y regreso', () {
      final r = GeometriaRuta.empalmarDesvio(ruta, puntos);
      expect(r, hasLength(5));
      expect(r.first, same(ruta.first));
      expect(r.last, same(ruta.last));
      expect(r[1].latitud, closeTo(3.41, 1e-6));
      expect(r[1].longitud, closeTo(-76.53, 1e-6));
      expect(r[2], same(puntos[1]));
      expect(r[3].latitud, closeTo(3.43, 1e-6));
    });

    test('marcado al revés queda en el sentido del bus', () {
      final r = GeometriaRuta.empalmarDesvio(ruta, puntos.reversed.toList());
      expect(r[1].latitud, closeTo(3.41, 1e-6));
      expect(r[3].latitud, closeTo(3.43, 1e-6));
    });

    test('sin puntos suficientes no hay desvío', () {
      expect(GeometriaRuta.empalmarDesvio(ruta, puntos.sublist(1)), isEmpty);
    });
  });

  group('Paradas durante un desvío', () {
    ParadaBus parada(String nombre, double latitud, int orden) => ParadaBus(
      nombre: nombre,
      latitud: latitud,
      longitud: -76.53,
      orden: orden,
      referencia: 'Frente a $nombre',
    );
    final paradas = [
      parada('Norte', 3.40, 1),
      parada('Centro', 3.42, 2),
      parada('Sur', 3.44, 3),
    ];
    const desvio = [
      CoordenadaGeo(latitud: 3.40, longitud: -76.53),
      CoordenadaGeo(latitud: 3.41, longitud: -76.53),
      CoordenadaGeo(latitud: 3.42, longitud: -76.52),
      CoordenadaGeo(latitud: 3.43, longitud: -76.53),
      CoordenadaGeo(latitud: 3.44, longitud: -76.53),
    ];

    test('quita la parada por la que no pasa y numera las demás', () {
      final fuera = GeometriaRuta.paradasSinServicio(paradas, desvio);
      expect(fuera.map((p) => p.nombre), ['Centro']);

      final siguen = GeometriaRuta.paradasAlternas(paradas, desvio);
      expect(siguen.map((p) => (p.nombre, p.orden)), [('Norte', 1), ('Sur', 2)]);
      expect(siguen.last.referencia, 'Frente a Sur');
    });

    test('si pasa por todas, o aún no hay recorrido, no cambia nada', () {
      final recta = [desvio.first, desvio.last];
      expect(GeometriaRuta.paradasAlternas(paradas, recta), isEmpty);
      expect(GeometriaRuta.paradasSinServicio(paradas, const []), isEmpty);
    });

    testWidgets('avisa qué parada queda sin bus y publica solo las demás', (
      tester,
    ) async {
      final flota = RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero);
      await flota.crearRuta(
        nombre: 'Ruta con paradas',
        origen: 'Norte',
        destino: 'Sur',
        tarifaCop: 2900,
        duracionEstimadaMin: 30,
        usaParadas: true,
        geometria: const [
          CoordenadaGeo(latitud: 3.40, longitud: -76.53),
          CoordenadaGeo(latitud: 3.42, longitud: -76.53),
          CoordenadaGeo(latitud: 3.44, longitud: -76.53),
        ],
        paradas: paradas,
      );
      final posicion = (await flota.listarRutas()).indexWhere(
        (r) => r.nombre == 'Ruta con paradas',
      );
      final rutas = _RutasEstrictas(flota: flota);
      await _abrirRutas(tester, flota: flota, rutas: rutas);

      await _tocar(tester, find.text('Activar desvío temporal').at(posicion));
      await _tocarLienzo(tester, 0.5, 0.3, editor: EditorDesvioRuta);
      await _tocarLienzo(tester, 0.75, 0.5, editor: EditorDesvioRuta);
      expect(find.textContaining('sin servicio'), findsNothing);
      await _tocarLienzo(tester, 0.5, 0.7, editor: EditorDesvioRuta);
      expect(
        find.text('Queda sin servicio la parada Centro.'),
        findsOneWidget,
      );
      await _tocar(tester, find.text('Publicar desvío'));

      expect(rutas.paradasRecibidas!.map((p) => p.nombre).toSet(), {
        'Norte',
        'Sur',
      });
      final publicada = (await flota.listarRutas())[posicion];
      expect(publicada.desvioActivo!.paradasAlternas, hasLength(2));
    });
  });

  group('Panel Empresa · Rutas', () {
    testWidgets('no publica un desvío sin dibujar por dónde va el bus', (
      tester,
    ) async {
      final flota = RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero);
      final rutas = _RutasEstrictas(flota: flota);
      await _abrirRutas(tester, flota: flota, rutas: rutas);

      await _tocar(tester, find.text('Activar desvío temporal').first);
      expect(find.byType(HojaDesvio), findsOneWidget);
      await _tocar(tester, find.text('Publicar desvío'));
      expect(find.textContaining('Marca al menos 3 puntos'), findsOneWidget);
      expect(rutas.recibido, isNull);

      await _tocarLienzo(tester, 0.5, 0.35, editor: EditorDesvioRuta);
      await _tocarLienzo(tester, 0.75, 0.5, editor: EditorDesvioRuta);
      await _tocarLienzo(tester, 0.45, 0.65, editor: EditorDesvioRuta);
      expect(find.textContaining('Con desvío:'), findsOneWidget);
      await _tocar(tester, find.text('Publicar desvío'));

      expect(find.byType(HojaDesvio), findsNothing);
      expect(find.text('Desvío activo'), findsOneWidget);
      expect(rutas.recibido!.length, greaterThanOrEqualTo(5));
    });

    testWidgets('el recorrido dibujado antes es el que se publica', (
      tester,
    ) async {
      final flota = RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero);
      await _abrirRutas(tester, flota: flota);

      await _tocar(tester, find.text('Dibujar recorrido alterno').first);
      await _tocarLienzo(tester, 0.5, 0.35, editor: EditorDesvioRuta);
      await _tocarLienzo(tester, 0.75, 0.5, editor: EditorDesvioRuta);
      await _tocarLienzo(tester, 0.45, 0.65, editor: EditorDesvioRuta);
      await _tocar(tester, find.text('Usar este recorrido'));
      expect(find.textContaining('Recorrido alterno listo'), findsOneWidget);
      await _tocar(tester, find.text('Activar desvío temporal').first);

      final ruta = (await flota.listarRutas()).first;
      expect(ruta.tieneDesvioActivo, isTrue);
      expect(ruta.geometriaVigente.first, same(ruta.geometria.first));
      expect(ruta.geometriaVigente.last, same(ruta.geometria.last));
    });

    testWidgets('muestra datos de la ruta y publica un desvío con su motivo', (
      tester,
    ) async {
      await _abrirRutas(tester);

      expect(find.text('Ruta E21 - Norte Sur'), findsOneWidget);
      expect(find.text('3 paradas'), findsOneWidget);
      expect(find.text('1 conductor'), findsNWidgets(2));

      await _tocar(tester, find.text('Cierre vial por evento urbano').first);
      await tester.tap(find.text('Obras en la vía').last);
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Activar desvío temporal').first);

      expect(find.text('Desvío activo'), findsOneWidget);
      expect(find.textContaining('Motivo: Obras en la vía'), findsOneWidget);

      await _tocar(tester, find.text('Restaurar ruta habitual'));
      expect(find.text('Desvío activo'), findsNothing);
      expect(find.text('Activar desvío temporal'), findsNWidgets(2));
    });

    testWidgets('pide escribir el motivo cuando se elige "Otro motivo"', (
      tester,
    ) async {
      await _abrirRutas(tester);

      await _tocar(tester, find.text('Cierre vial por evento urbano').first);
      await tester.tap(find.text('Otro motivo').last);
      await tester.pumpAndSettle();
      await _tocar(tester, find.text('Activar desvío temporal').first);

      expect(
        find.text('Escribe el motivo para los pasajeros.'),
        findsOneWidget,
      );
      expect(find.text('Desvío activo'), findsNothing);
    });

    testWidgets('crea una ruta trazando el recorrido y marcando paradas', (
      tester,
    ) async {
      await _abrirRutas(tester);
      await _tocar(tester, find.text('Crear ruta de bus'));
      expect(find.text('Nueva ruta de bus'), findsOneWidget);

      await tester.enterText(_camposHoja().at(0), 'Ruta A7 - Oriente');
      await tester.enterText(_camposHoja().at(1), 'Calipso');
      await tester.enterText(_camposHoja().at(2), 'Centro');

      await _tocar(tester, find.text('Crear ruta'));
      expect(
        find.textContaining('Toca el mapa al menos dos veces'),
        findsOneWidget,
      );

      await _tocarLienzo(tester, 0.75, 0.35);
      await _tocarLienzo(tester, 0.55, 0.5);
      await _tocarLienzo(tester, 0.4, 0.55);
      expect(find.textContaining('3 puntos'), findsOneWidget);

      await _tocar(tester, find.text('Marcar paradas'));
      await _tocarLienzo(tester, 0.75, 0.35);
      await _tocarLienzo(tester, 0.4, 0.55);
      expect(find.text('Parada 1'), findsOneWidget);
      expect(find.text('Parada 2'), findsOneWidget);

      await _tocar(tester, find.text('Crear ruta'));

      expect(find.byType(HojaRuta), findsNothing);
      expect(find.text('Ruta creada: Ruta A7 - Oriente.'), findsOneWidget);
      expect(find.text('Ruta A7 - Oriente'), findsOneWidget);
      expect(find.text('Calipso → Centro'), findsOneWidget);
    });

    testWidgets('edita una ruta y la deja con abordaje libre', (tester) async {
      await _abrirRutas(tester);

      await _tocar(tester, find.text('Editar ruta').first);
      expect(find.text('Editar ruta'), findsWidgets);

      await tester.enterText(_camposHoja().at(0), 'Ruta E21 Express');
      await _tocar(tester, find.text('Paradas oficiales').last);
      await _tocar(tester, find.text('Guardar ruta'));

      expect(find.byType(HojaRuta), findsNothing);
      expect(find.text('Ruta E21 Express'), findsOneWidget);
      expect(find.text('Abordaje libre'), findsNWidgets(2));
    });
  });
}
