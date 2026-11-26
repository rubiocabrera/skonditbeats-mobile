import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';

/// Prefijo del contenido del QR que muestra la TV: `SKONDIT-TV:123456`.
const prefijoQrTv = 'SKONDIT-TV:';

/// Extrae el código de 6 dígitos de lo que leyó la cámara o escribió el usuario.
/// Acepta el QR de la TV (`SKONDIT-TV:123456`) o el código solo, con espacios o
/// guiones ("123 456", "123-456"). Devuelve null si no es un código de TV.
String? codigoTv(String? texto) {
  if (texto == null) return null;
  var t = texto.trim().toUpperCase();
  if (t.startsWith(prefijoQrTv)) t = t.substring(prefijoQrTv.length);
  t = t.replaceAll(RegExp(r'[\s-]'), '');
  return RegExp(r'^[0-9]{6}$').hasMatch(t) ? t : null;
}

/// Una Smart TV vinculada a la cuenta.
class TvVinculada {
  const TvVinculada({required this.id, required this.nombre, required this.enLinea, this.ultimoContacto});

  final String id;
  final String nombre;
  final bool enLinea;
  final DateTime? ultimoContacto;

  factory TvVinculada.fromJson(Map<String, dynamic> j) => TvVinculada(
        id: j['id'] as String,
        nombre: (j['nombre'] as String?) ?? 'Smart TV',
        enLinea: j['en_linea'] == true,
        ultimoContacto: DateTime.tryParse((j['ultimo_contacto'] as String?) ?? '')?.toLocal(),
      );
}

/// Dónde suena el beat: en este teléfono o en la TV.
enum Destino { app, tv }

/// Estado de reproducción de la cuenta (lo que el teléfono ordenó y lo que reporta la TV).
class EstadoTv {
  const EstadoTv({
    this.beatId,
    this.beatNombre,
    this.positionSec = 0,
    this.durationSec = 0,
    this.playing = false,
    this.destino = Destino.app,
    this.volumen = 100,
    this.comando = 0,
    this.tvPositionSec,
    this.tvPlaying,
    this.tvReportadoAt,
  });

  final String? beatId;
  final String? beatNombre;
  final int positionSec;
  final int durationSec;
  final bool playing;
  final Destino destino;
  final int volumen;
  final int comando;
  final int? tvPositionSec;
  final bool? tvPlaying;
  final DateTime? tvReportadoAt;

  factory EstadoTv.fromJson(Map<String, dynamic> j) => EstadoTv(
        beatId: j['beat_id'] as String?,
        beatNombre: j['beat_nombre'] as String?,
        positionSec: (j['position_sec'] as num?)?.toInt() ?? 0,
        durationSec: (j['duration_sec'] as num?)?.toInt() ?? 0,
        playing: j['playing'] == true,
        destino: j['destino'] == 'tv' ? Destino.tv : Destino.app,
        volumen: (j['volumen'] as num?)?.toInt() ?? 100,
        comando: (j['comando'] as num?)?.toInt() ?? 0,
        tvPositionSec: (j['tv_position_sec'] as num?)?.toInt(),
        tvPlaying: j['tv_playing'] as bool?,
        tvReportadoAt: DateTime.tryParse((j['tv_reportado_at'] as String?) ?? '')?.toLocal(),
      );

  /// Posición más confiable: la que reportó la TV si es reciente; si no, la ordenada.
  int posicionActual(DateTime ahora) {
    final r = tvReportadoAt;
    if (tvPositionSec != null && r != null && ahora.difference(r).inSeconds < 15) {
      final avance = (tvPlaying ?? playing) ? ahora.difference(r).inSeconds : 0;
      final p = tvPositionSec! + avance;
      return durationSec > 0 ? p.clamp(0, durationSec) : p;
    }
    return positionSec;
  }
}

/// /api/tv: vincular, listar y desvincular TVs, y mandar órdenes de reproducción.
class TvRepository {
  TvRepository(this._dio);

  final Dio _dio;

  Future<TvVinculada> vincular(String codigo) => _run(() async {
        final res = await _dio.post<Map<String, dynamic>>('/tv/vincular', data: {'codigo': codigo});
        final tv = res.data!['tv'] as Map<String, dynamic>;
        return TvVinculada.fromJson({...tv, 'en_linea': true});
      }, mensajes: {
        404: 'El código no es válido o ya venció. Revisa el que muestra la TV.',
        429: 'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.',
      });

  Future<List<TvVinculada>> mias() => _run(() async {
        final res = await _dio.get<Map<String, dynamic>>('/tv/mias');
        return ((res.data?['tvs'] as List?) ?? []).cast<Map<String, dynamic>>().map(TvVinculada.fromJson).toList();
      });

  Future<void> desvincular(String id) => _run(() => _dio.delete<void>('/tv/$id'));

  Future<EstadoTv?> estado() => _run(() async {
        final res = await _dio.get<Map<String, dynamic>>('/tv/control');
        final r = res.data?['reproduccion'];
        return r is Map<String, dynamic> ? EstadoTv.fromJson(r) : null;
      });

  Future<EstadoTv?> ordenar({
    required String? beatId,
    required int positionSec,
    required int durationSec,
    required bool playing,
    required Destino destino,
    int? volumen,
  }) =>
      _run(() async {
        final res = await _dio.put<Map<String, dynamic>>('/tv/control', data: {
          'beat_id': beatId,
          'position_sec': positionSec < 0 ? 0 : positionSec,
          'duration_sec': durationSec < 0 ? 0 : durationSec,
          'playing': playing,
          'destino': destino.name,
          'volumen': ?volumen,
        });
        final r = res.data?['reproduccion'];
        return r is Map<String, dynamic> ? EstadoTv.fromJson(r) : null;
      });

  Future<T> _run<T>(Future<T> Function() request, {Map<int, String> mensajes = const {}}) async {
    try {
      return await request();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null && mensajes.containsKey(status)) throw ApiException(mensajes[status]!, statusCode: status);
      // Una API desplegada antes de la función de TV responde 404 en /tv/*.
      if (status == 404 && e.requestOptions.path == '/tv/mias') {
        throw ApiException('El servidor todavía no tiene la función de Smart TV.', statusCode: 404);
      }
      throw ApiException.fromDio(e);
    }
  }
}

final tvRepositoryProvider = Provider<TvRepository>((ref) => TvRepository(ref.watch(dioProvider)));

/// TVs vinculadas a la cuenta.
final misTvsProvider = FutureProvider.autoDispose<List<TvVinculada>>((ref) => ref.watch(tvRepositoryProvider).mias());
