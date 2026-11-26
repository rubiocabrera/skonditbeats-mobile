// Smart TV vinculada: lectura del QR / código y posición del control remoto.
import 'package:flutter_test/flutter_test.dart';
import 'package:skondit_beats_mobile/features/tv/data/tv_repository.dart';

void main() {
  group('codigoTv', () {
    test('acepta el QR de la TV y el código escrito a mano', () {
      expect(codigoTv('SKONDIT-TV:123456'), '123456');
      expect(codigoTv('skondit-tv:004321'), '004321');
      expect(codigoTv(' 123 456 '), '123456');
      expect(codigoTv('123-456'), '123456');
    });

    test('rechaza lo que no es un código de TV', () {
      for (final malo in [null, '', '12345', '1234567', 'abcdef', 'https://ejemplo.com', 'OTRO:123456']) {
        expect(codigoTv(malo), isNull, reason: '$malo');
      }
    });
  });

  group('EstadoTv.posicionActual', () {
    final ahora = DateTime(2026, 11, 25, 12);

    test('sin reporte de la TV usa la posición ordenada', () {
      const e = EstadoTv(positionSec: 30, durationSec: 180, playing: true);
      expect(e.posicionActual(ahora), 30);
    });

    test('con reporte reciente avanza con el reloj mientras suena', () {
      final e = EstadoTv(positionSec: 0, durationSec: 180, playing: true, tvPositionSec: 40, tvPlaying: true,
          tvReportadoAt: ahora.subtract(const Duration(seconds: 3)));
      expect(e.posicionActual(ahora), 43);
    });

    test('en pausa no avanza y nunca pasa de la duración', () {
      final pausa = EstadoTv(durationSec: 180, tvPositionSec: 40, tvPlaying: false,
          tvReportadoAt: ahora.subtract(const Duration(seconds: 5)));
      expect(pausa.posicionActual(ahora), 40);
      final final_ = EstadoTv(durationSec: 50, playing: true, tvPositionSec: 48, tvPlaying: true,
          tvReportadoAt: ahora.subtract(const Duration(seconds: 10)));
      expect(final_.posicionActual(ahora), 50);
    });

    test('un reporte viejo (TV apagada) se ignora', () {
      final e = EstadoTv(positionSec: 12, playing: true, tvPositionSec: 99, tvPlaying: true,
          tvReportadoAt: ahora.subtract(const Duration(seconds: 30)));
      expect(e.posicionActual(ahora), 12);
    });

    test('fromJson lee el destino y los campos de la TV', () {
      final e = EstadoTv.fromJson({
        'beat_id': 'b', 'beat_nombre': 'Night City', 'position_sec': 5, 'duration_sec': 100, 'playing': true,
        'destino': 'tv', 'volumen': 70, 'comando': 3, 'tv_position_sec': 6, 'tv_playing': true,
        'tv_reportado_at': '2026-11-25T18:00:00.000000+00:00',
      });
      expect(e.destino, Destino.tv);
      expect(e.volumen, 70);
      expect(e.comando, 3);
      expect(e.tvReportadoAt, isNotNull);
      expect(EstadoTv.fromJson({}).destino, Destino.app);
    });
  });
}
