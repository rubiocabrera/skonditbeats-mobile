import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../auth/presentation/auth_controller.dart';
import '../catalog/domain/beat.dart';
import '../player/player_controller.dart';
import 'data/tv_repository.dart';

/// Estado de la conexión con la Smart TV.
class TvCast {
  const TvCast({this.tvs = const [], this.tv, this.remoto, this.beat, this.error, this.enviando = false});

  /// TVs vinculadas a la cuenta (se refresca al abrir la pantalla de TV).
  final List<TvVinculada> tvs;

  /// TV a la que se está mandando el audio; null = suena en el teléfono.
  final TvVinculada? tv;

  /// Último estado leído de la API mientras suena en la TV.
  final EstadoTv? remoto;

  /// Beat que suena en la TV.
  final Beat? beat;
  final String? error;
  final bool enviando;

  bool get enTv => tv != null;
  bool get hayTvEnLinea => tvs.any((t) => t.enLinea);
  bool get reproduciendo => remoto?.tvPlaying ?? remoto?.playing ?? false;

  TvCast copyWith({
    List<TvVinculada>? tvs,
    TvVinculada? Function()? tv,
    EstadoTv? Function()? remoto,
    Beat? Function()? beat,
    String? Function()? error,
    bool? enviando,
  }) =>
      TvCast(
        tvs: tvs ?? this.tvs,
        tv: tv != null ? tv() : this.tv,
        remoto: remoto != null ? remoto() : this.remoto,
        beat: beat != null ? beat() : this.beat,
        error: error != null ? error() : this.error,
        enviando: enviando ?? this.enviando,
      );
}

/// El teléfono como control remoto de la Smart TV.
///
/// * "Reproducir en la TV": el audio local se pausa y la TV toma el beat en el mismo
///   segundo. Desde aquí se manda play/pausa, adelantar y volumen; la TV reporta su
///   posición real y el teléfono la consulta cada 2 s.
/// * Mientras suena en el teléfono y hay una TV vinculada, el teléfono publica lo que
///   suena para que la TV lo muestre ("Sonando en el teléfono") sin duplicar el audio.
class TvCastController extends Notifier<TvCast> {
  Timer? _sondeo;
  Timer? _espejo;
  DateTime _ultimoEspejo = DateTime.fromMillisecondsSinceEpoch(0);
  String? _ultimoEspejoClave;

  TvRepository get _repo => ref.read(tvRepositoryProvider);

  @override
  TvCast build() {
    ref.listen(authControllerProvider, (_, next) {
      if (next.isAuthenticated) {
        refrescarTvs();
      } else {
        _parar();
        state = const TvCast();
      }
    });
    ref.listen(playerProvider, (_, now) => _publicarEspejo(now));
    final player = ref.read(playerProvider.notifier);
    player.interceptarBeat = (beat) async {
      if (!state.enTv) return false;
      await tocarBeat(beat);
      return true;
    };
    ref.onDispose(() {
      _parar();
      player.interceptarBeat = null;
    });
    if (ref.read(authControllerProvider).isAuthenticated) Future.microtask(refrescarTvs);
    return const TvCast();
  }

  void _parar() {
    _sondeo?.cancel();
    _espejo?.cancel();
    _sondeo = null;
    _espejo = null;
  }

  Future<void> refrescarTvs() async {
    try {
      final tvs = await _repo.mias();
      state = state.copyWith(tvs: tvs);
      _ajustarEspejo();
    } on ApiException {
      // Sin red o API vieja: el teléfono sigue funcionando solo.
    }
  }

  // ── Reproducir en la TV ─────────────────────────────────────────────────────

  /// Manda a [tv] el beat que suena en el teléfono (o [beat]) desde el mismo segundo.
  Future<void> enviarATv(TvVinculada tv, {Beat? beat}) async {
    final player = ref.read(playerProvider.notifier).player;
    final local = ref.read(playerProvider).beat;
    final b = beat ?? local;
    if (b == null) return;
    final pos = b.id == local?.id ? player.position.inSeconds : 0;
    final dur = b.id == local?.id ? (player.duration?.inSeconds ?? 0) : 0;
    await ref.read(playerProvider.notifier).pausarLocal();
    state = state.copyWith(tv: () => tv, beat: () => b, error: () => null);
    await _ordenar(beatId: b.id, positionSec: pos, durationSec: dur, playing: true);
    _sondeo?.cancel();
    _sondeo = Timer.periodic(const Duration(seconds: 2), (_) => _leerRemoto());
  }

  /// Con la TV activa, tocar un beat lo manda a la TV (o pausa/reanuda si es el mismo).
  Future<void> tocarBeat(Beat beat) async {
    if (!state.enTv) return;
    if (state.beat?.id == beat.id) return playPausa();
    state = state.copyWith(beat: () => beat);
    await _ordenar(beatId: beat.id, positionSec: 0, durationSec: 0, playing: true);
  }

  Future<void> playPausa() async {
    final r = state.remoto;
    await _ordenar(
      beatId: state.beat?.id,
      positionSec: r?.posicionActual(DateTime.now()) ?? 0,
      durationSec: r?.durationSec ?? 0,
      playing: !state.reproduciendo,
    );
  }

  Future<void> adelantar(int segundos) async {
    final r = state.remoto;
    if (r == null) return;
    final destino = r.posicionActual(DateTime.now()) + segundos;
    await _ordenar(
      beatId: state.beat?.id,
      positionSec: r.durationSec > 0 ? destino.clamp(0, r.durationSec) : (destino < 0 ? 0 : destino),
      durationSec: r.durationSec,
      playing: state.reproduciendo,
    );
  }

  Future<void> volumen(int v) async {
    final r = state.remoto;
    await _ordenar(
      beatId: state.beat?.id,
      positionSec: r?.posicionActual(DateTime.now()) ?? 0,
      durationSec: r?.durationSec ?? 0,
      playing: state.reproduciendo,
      volumen: v.clamp(0, 100),
    );
  }

  /// Deja de usar la TV. Con [continuarAqui] el teléfono sigue desde donde iba la TV.
  Future<void> regresarAlTelefono({bool continuarAqui = true}) async {
    final r = state.remoto;
    final beat = state.beat;
    final pos = r?.posicionActual(DateTime.now()) ?? 0;
    _sondeo?.cancel();
    _sondeo = null;
    try {
      await _repo.ordenar(
          beatId: beat?.id, positionSec: pos, durationSec: r?.durationSec ?? 0, playing: false, destino: Destino.app);
    } on ApiException {
      // Si no hay red, la TV seguirá con la última orden; el teléfono retoma igual.
    }
    state = state.copyWith(tv: () => null, remoto: () => null, beat: () => null, error: () => null);
    if (continuarAqui && beat != null) {
      await ref.read(playerProvider.notifier).reproducirDesde(beat, Duration(seconds: pos));
    }
  }

  Future<void> _ordenar({
    required String? beatId,
    required int positionSec,
    required int durationSec,
    required bool playing,
    int? volumen,
  }) async {
    state = state.copyWith(enviando: true);
    try {
      final r = await _repo.ordenar(
        beatId: beatId,
        positionSec: positionSec,
        durationSec: durationSec,
        playing: playing,
        destino: Destino.tv,
        volumen: volumen,
      );
      state = state.copyWith(remoto: () => r, error: () => null, enviando: false);
    } on ApiException catch (e) {
      state = state.copyWith(error: () => e.message, enviando: false);
    }
  }

  Future<void> _leerRemoto() async {
    try {
      final r = await _repo.estado();
      if (r == null) return;
      // Otro teléfono de la misma cuenta regresó el audio a la app.
      if (r.destino == Destino.app) {
        _sondeo?.cancel();
        state = state.copyWith(tv: () => null, remoto: () => null, beat: () => null);
        return;
      }
      final reporte = r.tvReportadoAt;
      final callada = reporte == null || DateTime.now().difference(reporte).inSeconds > 15;
      state = state.copyWith(
        remoto: () => r,
        error: () => callada && r.playing ? 'La TV no responde. Revisa que siga encendida.' : null,
      );
    } on ApiException catch (e) {
      state = state.copyWith(error: () => e.message);
    }
  }

  // ── Espejo: la TV muestra lo que suena en el teléfono ───────────────────────

  void _ajustarEspejo() {
    final activo = state.tvs.isNotEmpty && !state.enTv;
    if (activo && _espejo == null) {
      // Corrige la deriva del reloj de la TV mientras suena.
      _espejo = Timer.periodic(const Duration(seconds: 10), (_) => _publicarEspejo(ref.read(playerProvider), forzar: true));
    } else if (!activo) {
      _espejo?.cancel();
      _espejo = null;
    }
  }

  Future<void> _publicarEspejo(NowPlaying now, {bool forzar = false}) async {
    if (state.tvs.isEmpty || state.enTv || now.loading) return;
    final beat = now.beat;
    final clave = '${beat?.id}:${now.playing}';
    if (!forzar && clave == _ultimoEspejoClave) return;
    if (forzar && !now.playing) return;
    // Como mucho una publicación por segundo (saltos rápidos entre beats).
    if (DateTime.now().difference(_ultimoEspejo).inMilliseconds < 1000 && !forzar) return;
    _ultimoEspejoClave = clave;
    _ultimoEspejo = DateTime.now();
    final player = ref.read(playerProvider.notifier).player;
    try {
      await _repo.ordenar(
        beatId: beat?.id,
        positionSec: player.position.inSeconds,
        durationSec: player.duration?.inSeconds ?? 0,
        playing: now.playing,
        destino: Destino.app,
      );
    } on ApiException {
      // El espejo es opcional: si falla, solo la TV deja de seguir al teléfono.
    }
  }
}

final tvCastProvider = NotifierProvider<TvCastController, TvCast>(TvCastController.new);
