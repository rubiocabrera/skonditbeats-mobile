import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../catalog/presentation/widgets/state_views.dart';
import '../../../contact/presentation/thread_screen.dart' show formatoFecha;
import '../../data/sesiones_repository.dart';

/// Dispositivos donde la cuenta tiene la sesión abierta. Se puede cerrar
/// cualquiera (un celular perdido, una computadora prestada) o todas menos esta.
class SesionesScreen extends ConsumerStatefulWidget {
  const SesionesScreen({super.key});

  @override
  ConsumerState<SesionesScreen> createState() => _SesionesScreenState();
}

class _SesionesScreenState extends ConsumerState<SesionesScreen> {
  bool _ocupado = false;

  Future<bool> _confirmar(String titulo, String texto, String boton) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(titulo),
          content: Text(texto),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(boton)),
          ],
        ),
      ) ==
      true;

  Future<void> _hacer(Future<String> Function() accion) async {
    setState(() => _ocupado = true);
    try {
      final msg = await accion();
      if (mounted) showAppSnack(context, msg, type: SnackType.success);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, type: SnackType.error);
    } finally {
      ref.invalidate(sesionesProvider);
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _cerrar(Sesion s) async {
    if (!await _confirmar(
      'Cerrar sesión',
      'Se cerrará la sesión en "${s.dispositivo}". '
          'Quien la use tendrá que volver a iniciar sesión.',
      'Cerrar',
    )) {
      return;
    }
    await _hacer(() async {
      await ref.read(sesionesRepositoryProvider).cerrar(s.id);
      return 'Sesión cerrada en ${s.dispositivo}';
    });
  }

  Future<void> _cerrarOtras() async {
    if (!await _confirmar(
      'Cerrar las demás sesiones',
      'Solo quedará abierta la de este celular. Úsalo si perdiste un equipo o crees que alguien más entró.',
      'Cerrar todas',
    )) {
      return;
    }
    await _hacer(() async {
      final n = await ref.read(sesionesRepositoryProvider).cerrarOtras();
      return n == 0 ? 'No había otras sesiones abiertas' : n == 1 ? 'Se cerró 1 sesión' : 'Se cerraron $n sesiones';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sesiones = ref.watch(sesionesProvider);
    final otras = sesiones.value?.where((s) => !s.actual).length ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Sesiones abiertas')),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(sesionesProvider.future).then((_) {}, onError: (_) {}),
        child: sesiones.when(
          skipLoadingOnRefresh: true,
          loading: () => const LoadingList(count: 3),
          error: (e, _) => ErrorView(
            message: e is ApiException ? e.message : 'No se pudieron cargar las sesiones',
            onRetry: () => ref.invalidate(sesionesProvider),
          ),
          data: (lista) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              AnchoMaximo(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Tu cuenta puede estar abierta en varios dispositivos a la vez. '
                      'Si no reconoces alguno, ciérralo y cambia tu contraseña.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 16),
                    if (lista.isEmpty)
                      const EmptyView(
                        icon: Icons.devices_other,
                        title: 'Sin sesiones registradas',
                        message:
                            'Esta sesión se abrió antes del registro de dispositivos. '
                            'Aparecerá aquí la próxima vez que inicies sesión.',
                      ),
                    for (final s in lista)
                      _SesionTile(sesion: s, onCerrar: _ocupado || s.actual ? null : () => _cerrar(s)),
                    const SizedBox(height: 16),
                    if (otras > 0)
                      OutlinedButton.icon(
                        onPressed: _ocupado ? null : _cerrarOtras,
                        icon: const Icon(Icons.logout),
                        label: Text(otras == 1 ? 'Cerrar la otra sesión' : 'Cerrar las otras $otras sesiones'),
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

class _SesionTile extends StatelessWidget {
  const _SesionTile({required this.sesion, required this.onCerrar});

  final Sesion sesion;
  final VoidCallback? onCerrar;

  @override
  Widget build(BuildContext context) {
    final d = sesion.dispositivo.toLowerCase();
    final icono = d.contains('android') || d.contains('ios')
        ? Icons.smartphone
        : d.contains('windows') || d.contains('mac') || d.contains('linux')
        ? Icons.computer
        : Icons.devices_other;
    final detalle = [
      if (sesion.ultimoUso != null) 'Último uso ${formatoFecha(sesion.ultimoUso!)}',
      if (sesion.ip != null) 'IP ${sesion.ip}',
    ].join(' · ');

    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: sesion.actual ? AppColors.primary : AppColors.border),
      ),
      child: ListTile(
        leading: Icon(icono, color: AppColors.primary),
        title: Text(sesion.dispositivo, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          sesion.actual ? 'Este dispositivo${detalle.isEmpty ? '' : '\n$detalle'}' : detalle,
          style: const TextStyle(color: AppColors.textMuted),
        ),
        isThreeLine: sesion.actual && detalle.isNotEmpty,
        trailing: sesion.actual
            ? const Icon(Icons.check_circle, color: AppColors.success)
            : IconButton(tooltip: 'Cerrar esta sesión', icon: const Icon(Icons.close), onPressed: onCerrar),
      ),
    );
  }
}
