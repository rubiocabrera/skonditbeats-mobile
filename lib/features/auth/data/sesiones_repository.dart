import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

/// Una sesión abierta de la cuenta (este celular, otro teléfono, la web…).
class Sesion {
  const Sesion({
    required this.id,
    required this.dispositivo,
    required this.actual,
    this.ip,
    this.inicio,
    this.ultimoUso,
  });

  final String id;
  final String dispositivo;
  final bool actual;
  final String? ip;
  final DateTime? inicio;
  final DateTime? ultimoUso;

  factory Sesion.fromJson(Map<String, dynamic> j) => Sesion(
    id: j['id'] as String,
    dispositivo: ((j['dispositivo'] as String?)?.trim().isNotEmpty ?? false)
        ? j['dispositivo'] as String
        : 'Dispositivo desconocido',
    actual: j['actual'] == true,
    ip: j['ip'] as String?,
    inicio: DateTime.tryParse((j['created_at'] as String?) ?? '')?.toLocal(),
    ultimoUso: DateTime.tryParse((j['ultimo_uso'] as String?) ?? '')?.toLocal(),
  );
}

/// GET/DELETE /api/sesiones y POST /api/sesiones/cerrar-otras.
class SesionesRepository {
  SesionesRepository(this._dio);

  final Dio _dio;

  Future<List<Sesion>> listar() => _run(() async {
    final res = await _dio.get<Map<String, dynamic>>('/sesiones');
    return ((res.data?['sesiones'] as List?) ?? []).cast<Map<String, dynamic>>().map(Sesion.fromJson).toList();
  });

  Future<void> cerrar(String id) => _run(() => _dio.delete<void>('/sesiones/$id'));

  /// Devuelve cuántas sesiones se cerraron.
  Future<int> cerrarOtras() => _run(() async {
    final res = await _dio.post<Map<String, dynamic>>('/sesiones/cerrar-otras', data: {});
    return (res.data?['cerradas'] as num?)?.toInt() ?? 0;
  });

  Future<T> _run<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      // Una API desplegada antes de las sesiones responde 404 en /sesiones.
      if (e.response?.statusCode == 404 && e.requestOptions.method == 'GET') {
        throw ApiException('El servidor todavía no tiene la gestión de sesiones.', statusCode: 404);
      }
      throw ApiException.fromDio(e);
    }
  }
}

final sesionesRepositoryProvider = Provider<SesionesRepository>((ref) => SesionesRepository(ref.watch(dioProvider)));

final sesionesProvider = FutureProvider.autoDispose<List<Sesion>>(
  (ref) => ref.watch(sesionesRepositoryProvider).listar(),
);

/// Cuántas otras sesiones tenía abiertas la cuenta al iniciar sesión en este
/// celular. La app lo muestra una vez y lo regresa a 0.
class AvisoOtrasSesiones extends Notifier<int> {
  @override
  int build() => 0;

  void avisar(int n) => state = n;
  void visto() => state = 0;
}

final avisoOtrasSesionesProvider = NotifierProvider<AvisoOtrasSesiones, int>(AvisoOtrasSesiones.new);
