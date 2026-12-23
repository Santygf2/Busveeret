import 'dart:convert';

import 'package:busveeret_app/app/rutas/rutas_app.dart';
import 'package:busveeret_app/app/tema/tema_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/autenticacion/modelos/modelos_autenticacion.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_conductores_empresa.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_empresas.dart';
import 'package:busveeret_app/modulos/empresa/modelos/modelos_wompi.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_registro_empresa.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Como el backend real: al iniciar sesión no devuelve la empresa.
class _AutenticacionSinEmpresa extends RepositorioAutenticacionSimulado {
  _AutenticacionSinEmpresa(this.rol) : super(retardoSimulado: Duration.zero);

  final RolUsuario rol;

  @override
  Future<SesionActiva> iniciarSesionCorreo({
    required String correo,
    required String contrasena,
    String? codigoOtp,
  }) async =>
      SesionActiva(rolActivo: rol, tokens: ParTokens.desdeJson(const {}));
}

class _EmpresasConEstado extends RepositorioEmpresasSimulado {
  _EmpresasConEstado(this.estado) : super(retardoSimulado: Duration.zero);

  /// `null` simula que la consulta falla.
  final String? estado;

  @override
  Future<EstadoEmpresaDetalle> obtenerMiEmpresa({
    EmpresaResumen? empresaFallback,
  }) async {
    if (estado == null) throw const ExcepcionApi(mensaje: 'Sin conexión');
    return EstadoEmpresaDetalle.desdeJson({
      'empresa': {
        'razon_social': 'Expreso Palmira',
        'codigo_empresa': 'BUS-REAL01',
        'estado_suscripcion': estado,
      },
    });
  }
}

Future<ProviderContainer> _entrar(
  WidgetTester tester, {
  required String? estado,
  RolUsuario rol = RolUsuario.adminEmpresa,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final contenedor = ProviderContainer(
    overrides: [
      proveedorRepositorioAutenticacion.overrideWithValue(
        _AutenticacionSinEmpresa(rol),
      ),
      proveedorRepositorioEmpresas.overrideWithValue(
        _EmpresasConEstado(estado),
      ),
    ],
  );
  addTearDown(contenedor.dispose);
  final enrutador = GoRouter(
    initialLocation: RutasApp.registroEmpresa,
    routes: [
      GoRoute(
        path: RutasApp.registroEmpresa,
        builder: (context, state) => const PantallaRegistroEmpresa(),
      ),
      GoRoute(
        path: RutasApp.pagoWompiEmpresa,
        builder: (context, state) => const Scaffold(body: Text('Pago')),
      ),
      GoRoute(
        path: RutasApp.panelEmpresa,
        builder: (context, state) => const Scaffold(body: Text('Panel')),
      ),
    ],
  );
  addTearDown(enrutador.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: contenedor,
      child: MaterialApp.router(
        theme: TemaBusveeret.cabinaOscura,
        routerConfig: enrutador,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Inicia sesión'));
  await tester.pumpAndSettle();
  final campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'admin@expreso.co');
  await tester.enterText(campos.at(1), 'EmpresaSegura2026!');
  await tester.enterText(campos.at(2), '123456');
  tester.widget<TextField>(find.byType(TextField).at(2)).onSubmitted!('');
  await tester.pumpAndSettle();
  return contenedor;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (estado, destino) in [
    ('activa', 'Panel'),
    ('pendiente_pago', 'Pago'),
    ('vencida', 'Pago'),
    (null, 'Panel'),
  ]) {
    testWidgets('sin empresa en la sesión, "$estado" lleva a $destino', (
      tester,
    ) async {
      final contenedor = await _entrar(tester, estado: estado);
      expect(find.text(destino), findsOneWidget);
      expect(
        contenedor.read(proveedorSesion)?.empresa?.codigoEmpresa,
        estado == null ? isNull : 'BUS-REAL01',
      );
    });
  }

  testWidgets('una cuenta que no es de empresa no entra al panel', (
    tester,
  ) async {
    final contenedor = await _entrar(
      tester,
      estado: 'activa',
      rol: RolUsuario.pasajero,
    );
    expect(find.textContaining('no administra una empresa'), findsOneWidget);
    expect(contenedor.read(proveedorSesion), isNull);
  });

  test('quitar la ruta habitual envía null explícito al backend', () async {
    Map<String, dynamic>? enviado;
    final repositorio = RepositorioConductoresEmpresaHttp(
      flota: RepositorioFlotaBusSimulado(retardoSimulado: Duration.zero),
      clienteApi: ClienteApi(
        urlBase: 'http://prueba',
        clienteHttp: MockClient((solicitud) async {
          enviado = jsonDecode(solicitud.body) as Map<String, dynamic>;
          return http.Response('{}', 200);
        }),
      ),
    );
    await repositorio.actualizar(
      conductor: const ConductorBus(
        id: 'c1',
        empresaId: 'e1',
        cedula: '1',
        nombre: 'Jairo',
        horariosTurno: [],
        rutaHabitualId: 'r1',
        activo: true,
      ),
      nombre: 'Jairo',
      turnos: const [],
    );
    expect(enviado, containsPair('ruta_habitual_id', null));
  });
}
