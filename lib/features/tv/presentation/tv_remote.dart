import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/presentation/widgets/cover_image.dart';
import '../data/tv_repository.dart';
import '../tv_cast_controller.dart';

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Botón "Reproducir en la TV" del mini reproductor. Solo aparece si hay una TV
/// vinculada y encendida (o si ya se está usando la TV).
class BotonTv extends ConsumerWidget {
  const BotonTv({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cast = ref.watch(tvCastProvider);
    if (!cast.enTv && !cast.hayTvEnLinea) return const SizedBox.shrink();
    return IconButton(
      tooltip: cast.enTv ? 'Control de la TV' : 'Reproducir en la TV',
      icon: Icon(cast.enTv ? Icons.cast_connected : Icons.cast,
          color: cast.enTv ? AppColors.primary : AppColors.textMuted),
      onPressed: () => cast.enTv ? mostrarControlTv(context) : elegirTv(context, ref),
    );
  }
}

/// Elige la TV (si hay varias encendidas) y le manda el beat que suena.
Future<void> elegirTv(BuildContext context, WidgetRef ref) async {
  final enLinea = ref.read(tvCastProvider).tvs.where((t) => t.enLinea).toList();
  if (enLinea.isEmpty) return;
  TvVinculada? tv = enLinea.length == 1 ? enLinea.first : null;
  tv ??= await showModalBottomSheet<TvVinculada>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(title: Text('Reproducir en', style: TextStyle(fontWeight: FontWeight.w700))),
          for (final t in enLinea)
            ListTile(
              leading: const Icon(Icons.tv, color: AppColors.primary),
              title: Text(t.nombre),
              onTap: () => Navigator.pop(ctx, t),
            ),
        ],
      ),
    ),
  );
  if (tv == null) return;
  HapticFeedback.lightImpact();
  await ref.read(tvCastProvider.notifier).enviarATv(tv);
  if (context.mounted) await mostrarControlTv(context);
}

Future<void> mostrarControlTv(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const ControlTv(),
    );

/// Control remoto: lo que suena en la TV con su avance, play/pausa, ±10 s y volumen.
class ControlTv extends ConsumerStatefulWidget {
  const ControlTv({super.key});

  @override
  ConsumerState<ControlTv> createState() => _ControlTvState();
}

class _ControlTvState extends ConsumerState<ControlTv> {
  Timer? _reloj;
  double? _volumen;

  @override
  void initState() {
    super.initState();
    // La posición avanza con el reloj del teléfono entre lecturas de la API.
    _reloj = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cast = ref.watch(tvCastProvider);
    final ctrl = ref.read(tvCastProvider.notifier);
    final tv = cast.tv;
    final beat = cast.beat;
    if (tv == null || beat == null) {
      // La TV se dejó de usar (desde aquí o desde otro teléfono).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.maybePop(context);
      });
      return const SizedBox(height: 120);
    }
    final r = cast.remoto;
    final dur = r?.durationSec ?? 0;
    final pos = r?.posicionActual(DateTime.now()) ?? 0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              const Icon(Icons.cast_connected, color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Sonando en ${tv.nombre}',
                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 16),
            CoverImage(url: beat.imagenUrl, size: 140, radius: 16),
            const SizedBox(height: 12),
            Text(beat.nombre, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text('${beat.genero} · ${beat.bpm} BPM', style: const TextStyle(color: AppColors.textMuted)),
            if (cast.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(cast.error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
              ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: dur > 0 ? (pos / dur).clamp(0.0, 1.0) : null,
              color: AppColors.primary,
              backgroundColor: AppColors.border,
              minHeight: 4,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(_mmss(pos)), Text(dur > 0 ? _mmss(dur) : '--:--')],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Atrasar 10 s',
                  iconSize: 36,
                  icon: const Icon(Icons.replay_10),
                  onPressed: cast.enviando ? null : () => ctrl.adelantar(-10),
                ),
                const SizedBox(width: 12),
                IconButton.filled(
                  tooltip: cast.reproduciendo ? 'Pausar en la TV' : 'Reproducir en la TV',
                  iconSize: 44,
                  style: IconButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.black),
                  icon: Icon(cast.reproduciendo ? Icons.pause : Icons.play_arrow),
                  onPressed: cast.enviando
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          ctrl.playPausa();
                        },
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'Adelantar 10 s',
                  iconSize: 36,
                  icon: const Icon(Icons.forward_10),
                  onPressed: cast.enviando ? null : () => ctrl.adelantar(10),
                ),
              ],
            ),
            Row(children: [
              const Icon(Icons.volume_down, color: AppColors.textMuted),
              Expanded(
                child: Slider(
                  value: _volumen ?? (r?.volumen ?? 100).toDouble(),
                  max: 100,
                  divisions: 20,
                  label: '${(_volumen ?? r?.volumen ?? 100).round()}%',
                  onChanged: (v) => setState(() => _volumen = v),
                  // Se manda al soltar, no en cada paso del deslizador.
                  onChangeEnd: (v) async {
                    await ctrl.volumen(v.round());
                    if (mounted) setState(() => _volumen = null);
                  },
                ),
              ),
              const Icon(Icons.volume_up, color: AppColors.textMuted),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => ctrl.regresarAlTelefono(),
                icon: const Icon(Icons.phone_android),
                label: const Text('Seguir escuchando en el teléfono'),
              ),
            ),
            TextButton(
              onPressed: () => ctrl.regresarAlTelefono(continuarAqui: false),
              child: const Text('Detener en la TV'),
            ),
          ],
        ),
      ),
    );
  }
}
