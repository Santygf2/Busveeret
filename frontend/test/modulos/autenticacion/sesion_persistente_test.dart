import 'package:busveeret_app/app/aplicacion_busveeret.dart';
import 'package:busveeret_app/modulos/autenticacion/datos/repositorio_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/autenticacion/modelos/modelos_autenticacion.dart';
import 'package:busveeret_app/modulos/autenticacion/presentacion/pantallas/pantalla_acceso.dart';
import 'package:busveeret_app/modulos/autenticacion/presentacion/pantallas/pantalla_bienvenida_busveeret.dart';
import 'package:busveeret_app/modulos/empresa/presentacion/pantallas/pantalla_dashboard_empresa.dart';
import 'package:busveeret_app/nucleo/almacenamiento/almacen_sesion.dart';
import 'package:busveeret_app/nucleo/proveedores_nucleo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

ProviderContainer _abrirApp(AlmacenSesion almacen) {
  final contenedor = ProviderContainer(
    overrides: [
      proveedorAlmacenSesion.overrideWithValue(almacen),
      proveedorRepositorioAutenticacion.overrideWithValue(
        RepositorioAutenticacionSimulado(retardoSimulado: Duration.zero),
      ),
    ],
  );
  addTearDown(contenedor.dispose);
  return contenedor;
}

Future<void> _entrarComoEmpresa(ProviderContainer app) async {
  await app
      .read(proveedorSesion.notifier)
      .iniciarSesionCorreo(
        correo: 'admin@transvalle.co',
        contrasena: 'EmpresaSegura2026!',
        codigoOtp: '123456',
      );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('al reabrir la app la empresa sigue con su sesión', () async {
    final almacen = AlmacenSesionMemoria();
    final antes = _abrirApp(almacen);
    await _entrarComoEmpresa(antes);
    const empresa = EmpresaResumen(
      id: 'emp-001',
      razonSocial: 'Transportes Ñandú S.A.S.',
      nit: '900',
      codigoEmpresa: 'BUS-X',
      correo: 'a@b.co',
      telefono: '3',
      direccion: 'Cali',
      estadoSuscripcion: EstadoSuscripcionEmpresa.activa,
    );
    antes.read(proveedorSesion.notifier).actualizarEmpresa(empresa);

    final sesion = _abrirApp(almacen).read(proveedorSesion)!;
    expect(sesion.rolActivo, RolUsuario.adminEmpresa);
    expect(sesion.usuario?.correo, 'admin@transvalle.co');
    expect(sesion.empresa?.razonSocial, empresa.razonSocial);
    expect(sesion.empresa?.estadoSuscripcion, empresa.estadoSuscripcion);
  });

  test('el conductor de bus también conserva su sesión', () async {
    final almacen = AlmacenSesionMemoria();
    await _abrirApp(almacen)
        .read(proveedorSesion.notifier)
        .iniciarSesionConductorBus(
          cedula: '1020304050',
          codigoEmpresa: 'BUS-A1B2C3',
        );

    final sesion = _abrirApp(almacen).read(proveedorSesion)!;
    expect(sesion.rolActivo, RolUsuario.conductorBus);
    expect(sesion.conductorBus?.nombre, 'Jairo Ramírez');
  });

  test('después de cerrar sesión no queda nada guardado', () async {
    final almacen = AlmacenSesionMemoria();
    final app = _abrirApp(almacen);
    await _entrarComoEmpresa(app);
    await app.read(proveedorSesion.notifier).cerrarSesion();

    expect(almacen.datosSesion, isNull);
    expect(almacen.tokenRefresco, isNull);
    expect(_abrirApp(almacen).read(proveedorSesion), isNull);
  });

  test('unos datos guardados con otro formato piden entrar de nuevo', () async {
    final almacen = AlmacenSesionMemoria();
    await almacen.guardarTokens(tokenAcceso: 'a', tokenRefresco: 'r');
    await almacen.guardarDatosSesion('{"rol_activo":"otro"}');

    expect(_abrirApp(almacen).read(proveedorSesion), isNull);
  });

  testWidgets('con sesión abre el panel y al vencer vuelve al acceso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final almacen = AlmacenSesionMemoria();
    final app = _abrirApp(almacen);
    await tester.runAsync(() => _entrarComoEmpresa(app));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app,
        child: const AplicacionBusveeret(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PantallaDashboardEmpresa), findsOneWidget);
    expect(find.byType(PantallaBienvenidaBusveeret), findsNothing);

    app.read(proveedorAvisoSesionVencida.notifier).avisar();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PantallaAcceso), findsOneWidget);
    expect(find.textContaining('Tu sesión venció'), findsOneWidget);
    expect(app.read(proveedorSesion), isNull);
    expect(almacen.tokenRefresco, isNull);
  });
}
