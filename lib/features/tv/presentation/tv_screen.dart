import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/responsive.dart';
import '../../catalog/presentation/widgets/state_views.dart';
import '../../contact/presentation/thread_screen.dart' show formatoFecha;
import '../data/tv_repository.dart';
import '../tv_cast_controller.dart';

/// Smart TV vinculadas a la cuenta: vincular una nueva (QR o código) y desvincular.
class TvScreen extends ConsumerStatefulWidget {
  const TvScreen({super.key});

  @override
  ConsumerState<TvScreen> createState() => _TvScreenState();
}

class _TvScreenState extends ConsumerState<TvScreen> {
  bool _ocupado = false;

  Future<void> _refrescar() async {
    ref.invalidate(misTvsProvider);
    await ref.read(tvCastProvider.notifier).refrescarTvs();
  }

  Future<void> _vincular() async {
    final tv = await Navigator.of(context).push<TvVinculada>(
      MaterialPageRoute(builder: (_) => const VincularTvScreen()),
    );
    if (tv == null || !mounted) return;
    showAppSnack(
      context,
      'Listo: "${tv.nombre}" ya muestra tu biblioteca',
      type: SnackType.success,
    );
    await _refrescar();
  }

  Future<void> _desvincular(TvVinculada tv) async {
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Desvincular TV'),
            content: Text(
              '"${tv.nombre}" dejará de mostrar tu biblioteca y tendrás que vincularla de nuevo.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Desvincular'),
              ),
            ],
          ),
        ) ==
        true;
    if (!ok) return;
    setState(() => _ocupado = true);
    try {
      if (ref.read(tvCastProvider).tv?.id == tv.id) {
        await ref
            .read(tvCastProvider.notifier)
            .regresarAlTelefono(continuarAqui: false);
      }
      await ref.read(tvRepositoryProvider).desvincular(tv.id);
      if (mounted) {
        showAppSnack(context, 'TV desvinculada', type: SnackType.success);
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, type: SnackType.error);
    } finally {
      await _refrescar();
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tvs = ref.watch(misTvsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Smart TV')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _ocupado ? null : _vincular,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Vincular TV'),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _refrescar,
        child: tvs.when(
          skipLoadingOnRefresh: true,
          loading: () => const LoadingList(count: 2),
          error: (e, _) => ErrorView(
            message: e is ApiException
                ? e.message
                : 'No se pudieron cargar tus TVs',
            onRetry: _refrescar,
          ),
          data: (lista) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              AnchoMaximo(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Abre SkonditBeats TV en tu pantalla y escanea el código que aparece. '
                      'La TV mostrará los beats que compraste y podrás controlarla desde aquí: '
                      'toca el ícono de transmitir en el reproductor.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 16),
                    if (lista.isEmpty)
                      const EmptyView(
                        icon: Icons.tv_off,
                        title: 'Sin TVs vinculadas',
                        message:
                            'Toca "Vincular TV" y apunta la cámara al código QR de la pantalla.',
                      ),
                    for (final tv in lista)
                      Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.tv,
                            color: tv.enLinea
                                ? AppColors.primary
                                : AppColors.textMuted,
                          ),
                          title: Text(
                            tv.nombre,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            tv.enLinea
                                ? 'Encendida'
                                : tv.ultimoContacto == null
                                ? 'Sin conexión'
                                : 'Vista por última vez: ${formatoFecha(tv.ultimoContacto!)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Desvincular',
                            icon: const Icon(Icons.link_off),
                            onPressed: _ocupado ? null : () => _desvincular(tv),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lector del QR de la TV, con la opción de escribir el código a mano (sin cámara,
/// permiso negado o QR dañado).
class VincularTvScreen extends ConsumerStatefulWidget {
  const VincularTvScreen({super.key});

  @override
  ConsumerState<VincularTvScreen> createState() => _VincularTvScreenState();
}

class _VincularTvScreenState extends ConsumerState<VincularTvScreen> {
  // La cámara se enciende solo cuando el usuario lo pide (y se pide el permiso ahí).
  final _scanner = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    autoStart: false,
  );
  final _codigo = TextEditingController();
  bool _escaneando = false;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _scanner.dispose();
    _codigo.dispose();
    super.dispose();
  }

  void _detectado(BarcodeCapture captura) {
    if (_enviando) return;
    for (final b in captura.barcodes) {
      final codigo = codigoTv(b.rawValue);
      if (codigo != null) {
        _vincular(codigo);
        return;
      }
    }
    setState(() => _error = 'Ese QR no es de SkonditBeats TV');
  }

  Future<void> _vincular(String codigo) async {
    setState(() {
      _enviando = true;
      _error = null;
    });
    if (_escaneando) await _scanner.stop();
    try {
      final tv = await ref.read(tvRepositoryProvider).vincular(codigo);
      HapticFeedback.heavyImpact();
      if (mounted) Navigator.pop(context, tv);
    } on ApiException catch (e) {
      HapticFeedback.vibrate();
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = e.message;
      });
      if (_escaneando) await _scanner.start();
    }
  }

  Future<void> _escanear() async {
    setState(() {
      _escaneando = true;
      _error = null;
    });
    try {
      await _scanner.start();
    } on MobileScannerException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.errorCode == MobileScannerErrorCode.permissionDenied
              ? 'Sin permiso de cámara. Escribe el código de la TV abajo.'
              : 'No se pudo abrir la cámara. Escribe el código abajo.',
        );
      }
    }
  }

  void _manual() {
    final codigo = codigoTv(_codigo.text);
    if (codigo == null) {
      setState(() => _error = 'El código tiene 6 dígitos');
      return;
    }
    FocusScope.of(context).unfocus();
    _vincular(codigo);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vincular TV')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AnchoMaximo(
            maximo: Pantalla.anchoLectura,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Apunta la cámara al código QR que muestra la TV.',
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 12),
                if (!_escaneando)
                  SizedBox(
                    height: 180,
                    child: OutlinedButton.icon(
                      onPressed: _enviando ? null : _escanear,
                      icon: const Icon(Icons.qr_code_scanner, size: 48),
                      label: const Text(
                        'Escanear el código QR',
                        style: TextStyle(fontSize: 18),
                      ),
                    ),
                  )
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          MobileScanner(
                            controller: _scanner,
                            onDetect: _detectado,
                            errorBuilder: (context, error) =>
                                _SinCamara(error: error),
                          ),
                          IgnorePointer(
                            child: Center(
                              child: FractionallySizedBox(
                                widthFactor: 0.65,
                                heightFactor: 0.65,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: AppColors.primary,
                                      width: 3,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_enviando)
                            const ColoredBox(
                              color: Colors.black54,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                const SizedBox(height: 20),
                const Text(
                  '¿No puedes escanear? Escribe el código de 6 dígitos:',
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _codigo,
                        keyboardType: TextInputType.number,
                        maxLength: 7,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                        ],
                        decoration: const InputDecoration(
                          hintText: '123 456',
                          counterText: '',
                        ),
                        onSubmitted: (_) => _manual(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 120,
                      // El tema da a los botones ancho infinito (Size.fromHeight); en un Row hay que acotarlo.
                      child: FilledButton(
                      onPressed: _enviando ? null : _manual,
                      child: const Text('Vincular'),
                    ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SinCamara extends StatelessWidget {
  const _SinCamara({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final permiso = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: AppColors.surfaceHigh,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                size: 48,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                permiso
                    ? 'Sin permiso de cámara. Actívalo en Ajustes > Apps > SkonditBeats, '
                          'o escribe el código abajo.'
                    : 'No se pudo abrir la cámara. Escribe el código abajo.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
