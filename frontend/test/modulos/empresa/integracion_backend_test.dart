/// Recorrido completo de Empresa contra el backend real, con los mismos
/// repositorios que usa la app. No corre en la suite normal; con el backend
/// arriba (PostgreSQL, Redis y Mailpit, ver `backend/README.md`):
///
/// flutter test test/modulos/empresa/integracion_backend_test.dart
///   --dart-define=MODO_SIMULADO_BUSVEERET=false
///   --dart-define=WOMPI_SECRETO_EVENTOS=(el del .env local)
library;

import 'dart:convert';
import 'dart:math';

import 'package:busveeret_app/modulos/autenticacion/estado/controlador_sesion.dart';
import 'package:busveeret_app/modulos/autenticacion/modelos/modelos_autenticacion.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_conductores_empresa.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_empresas.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_monitoreo_empresa.dart';
import 'package:busveeret_app/modulos/empresa/datos/repositorio_rutas_empresa.dart';
import 'package:busveeret_app/modulos/empresa/dominio/eventos_flota.dart';
import 'package:busveeret_app/modulos/empresa/modelos/modelos_wompi.dart';
import 'package:busveeret_app/modulos/flota_bus/datos/repositorio_flota_bus.dart';
import 'package:busveeret_app/modulos/flota_bus/modelos/modelos_flota_bus.dart';
import 'package:busveeret_app/nucleo/configuracion/configuracion_entorno.dart';
import 'package:busveeret_app/nucleo/red/cliente_api.dart';
// Transitiva: solo se usa aquí para firmar el aviso de Wompi.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _secretoEventos = String.fromEnvironment('WOMPI_SECRETO_EVENTOS');
const _mailpit = 'http://127.0.0.1:8025';

/// Lo que Wompi enviaría al backend al resolverse un pago.
Future<void> _avisarWompi(
  String referencia,
  int centavos,
  String estado,
) async {
  final id = 'tx-${Random().nextInt(1 << 31)}';
  const marca = 1766500000;
  final firma = sha256
      .convert(utf8.encode('$id$estado$centavos$marca$_secretoEventos'))
      .toString();
  final respuesta = await http.post(
    Uri.parse(
      '${ConfiguracionEntorno.urlApiAutenticacion}/empresas/webhooks/wompi',
    ),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'event': 'transaction.updated',
      'environment': 'test',
      'timestamp': marca,
      'data': {
        'transaction': {
          'id': id,
          'status': estado,
          'amount_in_cents': centavos,
          'currency': 'COP',
          'reference': referencia,
        },
      },
      'signature': {
        'properties': [
          'transaction.id',
          'transaction.status',
          'transaction.amount_in_cents',
        ],
        'checksum': firma,
      },
    }),
  );
  expect(respuesta.statusCode, 200, reason: respuesta.body);
}

Future<String> _otpDelCorreo(String correo) async {
  for (var i = 0; i < 20; i++) {
    final r = await http.get(
      Uri.parse(
        '$_mailpit/api/v1/search?query=${Uri.encodeQueryComponent('to:$correo')}',
      ),
    );
    final mensajes = (jsonDecode(r.body) as Map)['messages'] as List;
    if (mensajes.isNotEmpty) {
      final m = await http.get(
        Uri.parse('$_mailpit/api/v1/message/${(mensajes.first as Map)['ID']}'),
      );
      final texto = (jsonDecode(m.body) as Map)['Text'].toString();
      return RegExp(r'\b\d{6}\b').firstMatch(texto)!.group(0)!;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  throw StateError('No llegó el OTP a Mailpit.');
}

void main() {
  test(
    'Empresa de punta a punta',
    () async {
      final app = ProviderContainer();
      final cabina = ProviderContainer();
      addTearDown(app.dispose);
      addTearDown(cabina.dispose);

      final n = 100000000 + Random().nextInt(899999999);
      final correo = 'flota$n@example.com';
      final nit = '$n-1';
      const clave = 'EmpresaSegura2026!';
      Future<SesionActiva> registrar(String correoNuevo) => app
          .read(proveedorSesion.notifier)
          .registrarEmpresa(
            razonSocial: 'Transportes Integración',
            nit: nit,
            correoCorporativo: correoNuevo,
            contrasena: clave,
            telefono: '6025550101',
            direccion: 'Calle 5 # 10-20, Cali',
          );
      Matcher falla(String codigo) => throwsA(
        isA<ExcepcionApi>().having((e) => e.codigoInterno, 'código', codigo),
      );

      // Registro y NIT duplicado.
      final registro = await registrar(correo);
      expect(registro.empresa!.codigoEmpresa, startsWith('BUS-'));
      expect(
        registro.empresa!.estadoSuscripcion,
        EstadoSuscripcionEmpresa.pendientePago,
      );
      await expectLater(registrar('otro$correo'), falla('NIT_DUPLICADO'));

      // Pago: rechazado, nuevo intento y aprobado.
      final empresas = app.read(proveedorRepositorioEmpresas);
      Future<EstadoEmpresaDetalle> pagar(String estado) async {
        final c = await empresas.iniciarCheckoutWompi(
          empresa: registro.empresa!,
          montoCop: 150000,
        );
        expect(c.urlCheckout, startsWith('https://checkout.wompi.co/'));
        await _avisarWompi(c.referenciaPago, c.montoCentavos, estado);
        final d = await empresas.obtenerMiEmpresa();
        expect(d.suscripciones.first.referenciaPago, c.referenciaPago);
        return d;
      }

      expect((await pagar('DECLINED')).suscripciones.first.estado, 'rechazada');
      final activa = await pagar('APPROVED');
      expect(activa.empresa.estadoSuscripcion, EstadoSuscripcionEmpresa.activa);
      expect(activa.empresa.suscripcionVigenteHasta, isNotNull);

      // Inicio de sesión con OTP: el backend no devuelve la empresa.
      final sesiones = app.read(proveedorSesion.notifier);
      await sesiones.solicitarOtp(correo: correo);
      final sesion = await sesiones.iniciarSesionCorreo(
        correo: correo,
        contrasena: clave,
        codigoOtp: await _otpDelCorreo(correo),
      );
      expect(sesion.rolActivo, RolUsuario.adminEmpresa);
      expect(sesion.empresa, isNull);
      final empresa = (await empresas.obtenerMiEmpresa()).empresa;
      expect(empresa.codigoEmpresa, registro.empresa!.codigoEmpresa);

      // Rutas: crear y editar.
      final rutas = app.read(proveedorRepositorioRutasEmpresa);
      const trazado = [
        CoordenadaGeo(latitud: 3.485, longitud: -76.512),
        CoordenadaGeo(latitud: 3.4516, longitud: -76.532),
        CoordenadaGeo(latitud: 3.375, longitud: -76.533),
      ];
      DatosRuta datos(String nombre) => (
        nombre: nombre,
        origen: 'Menga',
        destino: 'Universidades',
        tarifaCop: 2900,
        duracionEstimadaMin: 1,
        usaParadas: true,
        trazado: trazado,
        paradas: const [
          ParadaBus(
            nombre: 'Menga',
            latitud: 3.485,
            longitud: -76.512,
            orden: 1,
          ),
          ParadaBus(
            nombre: 'Univalle',
            latitud: 3.375,
            longitud: -76.533,
            orden: 2,
          ),
        ],
      );
      final creada = await rutas.crear(datos('E21'));
      final ruta = await rutas.actualizar(creada, datos('E21 Express'));
      expect(ruta.nombre, 'E21 Express');
      expect(ruta.paradas, hasLength(2));
      expect(ruta.geometria.first.latitud, 3.485);

      // Conductores: crear, duplicado, turnos, quitar ruta y reactivar.
      final conductores = app.read(proveedorRepositorioConductoresEmpresa);
      const todoElDia = [
        TurnoHorario(horaInicio: '00:00', horaFin: '12:00'),
        TurnoHorario(horaInicio: '12:00', horaFin: '23:59'),
      ];
      Future<ConductorBus> crearConductor() => conductores.crear(
        cedula: '$n',
        nombre: 'Jairo Ramírez',
        turnos: todoElDia,
        rutaHabitualId: ruta.id,
      );
      final conductor = await crearConductor();
      await expectLater(crearConductor(), falla('CONDUCTOR_BUS_DUPLICADO'));
      Future<ConductorBus> editar(String? rutaId) => conductores.actualizar(
        conductor: conductor,
        nombre: 'Jairo R.',
        turnos: todoElDia,
        rutaHabitualId: rutaId,
      );
      expect((await editar(null)).rutaHabitualId, isNull);
      expect((await editar(ruta.id)).rutaHabitualId, ruta.id);
      expect((await conductores.desactivar(conductor)).activo, isFalse);
      final reactivado = await conductores.reactivar(conductor);
      expect(reactivado.activo, isTrue);
      expect(reactivado.rutaHabitualId, ruta.id);

      // Canal en vivo, con un conductor transmitiendo de verdad.
      final monitoreo = app.read(proveedorRepositorioMonitoreoEmpresa);
      final eventos = <EventoFlota>[];
      final escucha = monitoreo.escucharEventos().listen(eventos.add);
      addTearDown(escucha.cancel);
      Future<void> esperar<T extends EventoFlota>([
        bool Function(T evento)? cumple,
      ]) async {
        final limite = DateTime.now().add(const Duration(seconds: 8));
        while (!eventos.whereType<T>().any(cumple ?? (_) => true)) {
          if (DateTime.now().isAfter(limite)) fail('No llegó $T por el canal');
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }

      await esperar<CanalAbierto>();
      // El canal se abre un instante antes de que el servidor se suscriba.
      await Future<void>.delayed(const Duration(milliseconds: 500));

      await cabina
          .read(proveedorSesion.notifier)
          .iniciarSesionConductorBus(
            cedula: '$n',
            codigoEmpresa: empresa.codigoEmpresa,
          );
      final flotaCabina = cabina.read(proveedorRepositorioFlotaBus);
      await flotaCabina.iniciarViajeConductor(
        rutaId: ruta.id,
        latitudInicial: 3.485,
        longitudInicial: -76.512,
        turnosConductor: todoElDia,
      );
      final tablero = await monitoreo.obtenerTablero();
      expect(tablero.conductoresEnRuta, 1);
      expect(tablero.viajesActivos.single.conductorId, conductor.id);

      await flotaCabina.enviarTelemetriaConductor(
        latitud: 3.47,
        longitud: -76.52,
        velocidadKmh: 32,
        rumboGrados: 200,
      );
      // Iniciar el viaje también publica una posición: se espera la nueva.
      await esperar<PosicionBus>(
        (e) => e.aplicarA(tablero)?.viajesActivos.single.latitud == 3.47,
      );
      final movido = eventos
          .whereType<PosicionBus>()
          .last
          .aplicarA(tablero)!
          .viajesActivos
          .single;
      expect(movido.latitud, 3.47);
      expect(movido.velocidadKmh, 32);

      // Desvío: sin recorrido se rechaza; con él se publica y se restaura.
      await expectLater(
        rutas.configurarDesvio(ruta, activo: true, motivo: 'Obras'),
        throwsA(isA<ExcepcionApi>()),
      );
      final desviada = await rutas.configurarDesvio(
        ruta,
        activo: true,
        motivo: 'Obras en la vía',
        recorridoAlterno: [
          trazado.first,
          const CoordenadaGeo(latitud: 3.43, longitud: -76.5),
          trazado.last,
        ],
        paradasAlternas: [ruta.paradas.first],
      );
      expect(desviada.tieneDesvioActivo, isTrue);
      expect(desviada.desvioActivo!.paradasAlternas.single.nombre, 'Menga');
      expect(desviada.geometriaVigente[1].longitud, -76.5);
      await esperar<DesvioActualizado>();
      final habitual = await rutas.configurarDesvio(ruta, activo: false);
      expect(habitual.tieneDesvioActivo, isFalse);

      await flotaCabina.finalizarViajeConductor();
      await esperar<ViajeFinalizado>();
      expect((await monitoreo.obtenerTablero()).viajesActivos, isEmpty);
    },
    skip: ConfiguracionEntorno.usarModoSimulado
        ? 'Necesita el backend real (ver el inicio del archivo).'
        : false,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
