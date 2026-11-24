// Sesiones abiertas, gestor de paquetes, baja de cuentas y diseño adaptable.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skondit_beats_mobile/core/widgets/responsive.dart';
import 'package:skondit_beats_mobile/features/admin/data/admin_repository.dart';
import 'package:skondit_beats_mobile/features/auth/data/sesiones_repository.dart';

/// Dio que responde siempre lo mismo y guarda la última petición.
Dio dioFalso(int status, Object? cuerpo, {List<RequestOptions>? peticiones}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://api.test'));
  dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
    peticiones?.add(o);
    final r = Response<dynamic>(requestOptions: o, statusCode: status, data: cuerpo);
    if (status >= 400) {
      h.reject(DioException.badResponse(statusCode: status, requestOptions: o, response: r));
    } else {
      h.resolve(r);
    }
  }));
  return dio;
}

void main() {
  group('Sesiones', () {
    test('lee la lista de la API con la sesión actual marcada', () async {
      final repo = SesionesRepository(dioFalso(200, {
        'sesiones': [
          {'id': 'a', 'dispositivo': 'HUAWEI FRL-L23 - Android 10', 'actual': true, 'ultimo_uso': '2026-11-24T18:00:00+00:00'},
          {'id': 'b', 'dispositivo': null, 'actual': false, 'ip': '187.1.2.3'},
        ],
      }));
      final l = await repo.listar();
      expect(l.length, 2);
      expect(l.first.actual, isTrue);
      expect(l.first.ultimoUso, isNotNull);
      expect(l.last.dispositivo, 'Dispositivo desconocido');
      expect(l.last.ip, '187.1.2.3');
    });

    test('con una API sin sesiones (404) da un mensaje claro', () async {
      final repo = SesionesRepository(dioFalso(404, {'message': 'Route GET:/api/sesiones not found', 'statusCode': 404}));
      await expectLater(repo.listar(), throwsA(predicate((e) => '$e'.contains('todavía no tiene'))));
    });

    test('"cerrar las demás" devuelve cuántas se cerraron', () async {
      final peticiones = <RequestOptions>[];
      final repo = SesionesRepository(dioFalso(200, {'cerradas': 2}, peticiones: peticiones));
      expect(await repo.cerrarOtras(), 2);
      expect(peticiones.single.path, '/sesiones/cerrar-otras');
    });
  });

  group('Paquetes y cuentas (admin)', () {
    test('PackInput quita beats repetidos y vacía la descripción en blanco', () {
      const p = PackInput(nombre: '  Trap pack ', precio: 500, beatIds: ['a', 'b', 'a'], descripcion: '   ');
      expect(p.toJson(), {'nombre': 'Trap pack', 'precio': 500, 'beat_ids': ['a', 'b'], 'descripcion': null, 'imagen_url': null});
    });

    test('el alta de un paquete manda Idempotency-Key', () async {
      final peticiones = <RequestOptions>[];
      final repo = AdminRepository(dioFalso(201, {'pack': {'id': 'p1'}}, peticiones: peticiones));
      const datos = PackInput(nombre: 'Pack', precio: 1, beatIds: ['a']);
      expect(await repo.createPack(datos, clave: 'clave-1'), 'p1');
      expect(peticiones.single.headers.values, contains('clave-1'));
    });

    test('la baja de una cuenta distingue borrada de anonimizada', () async {
      expect(await AdminRepository(dioFalso(200, {'modo': 'borrada'})).deleteUser('u'), BajaCuenta.borrada);
      expect(await AdminRepository(dioFalso(200, {'modo': 'anonimizada'})).deleteUser('u'), BajaCuenta.anonimizada);
    });
  });

  group('Diseño adaptable', () {
    test('columnas según el ancho disponible', () {
      expect(Pantalla.columnas(360, minimo: 380), 1); // teléfono vertical
      expect(Pantalla.columnas(800, minimo: 380), 2); // teléfono horizontal
      expect(Pantalla.columnas(1280, minimo: 380), 3); // tablet
      expect(Pantalla.columnas(5000, minimo: 380), 4); // tope
    });

    for (final (ancho, esperado) in [(360.0, 360.0), (1280.0, Pantalla.anchoLista)]) {
      testWidgets('AnchoMaximo en $ancho dp deja el contenido en $esperado dp', (t) async {
        t.view.physicalSize = Size(ancho, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        const clave = Key('contenido');
        await t.pumpWidget(const MaterialApp(
          home: Scaffold(body: AnchoMaximo(child: ColoredBox(key: clave, color: Colors.red))),
        ));
        expect(t.getSize(find.byKey(clave)).width, esperado);
        expect(t.getSize(find.byKey(clave)).height, 800, reason: 'conserva el alto del body');
      });
    }
  });
}
