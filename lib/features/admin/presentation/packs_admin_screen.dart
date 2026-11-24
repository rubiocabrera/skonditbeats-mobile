import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../core/widgets/responsive.dart';
import '../../auth/presentation/app_lock_controller.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/beat.dart';
import '../../catalog/domain/pack.dart';
import '../../catalog/presentation/widgets/cover_image.dart';
import '../../catalog/presentation/widgets/state_views.dart';
import '../../transfers/transfer_manager.dart';
import '../data/admin_repository.dart';
import 'beats_admin_screen.dart' show validarArchivo;

/// Gestor de paquetes: alta, edición (datos, beats y portada) y baja.
/// La API ya lo permitía; antes solo la web tenía la pantalla.
class PacksAdminScreen extends ConsumerWidget {
  const PacksAdminScreen({super.key});

  Future<void> _abrir(BuildContext context, WidgetRef ref, [Pack? pack]) async {
    final guardado = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: Pantalla.anchoLectura),
      builder: (_) => PackForm(pack: pack),
    );
    if (guardado == true) ref.invalidate(packsProvider);
  }

  Future<void> _eliminar(BuildContext context, WidgetRef ref, Pack pk) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar paquete'),
        content: Text('"${pk.nombre}" dejará de venderse. Quien ya lo compró conserva sus beats.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(adminRepositoryProvider).deletePack(pk.id);
      ref.invalidate(packsProvider);
      if (context.mounted) showAppSnack(context, 'Paquete eliminado', type: SnackType.success);
    } on ApiException catch (e) {
      if (context.mounted) showAppSnack(context, e.message, type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packs = ref.watch(packsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Gestor de paquetes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrir(context, ref),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo paquete'),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(packsProvider.future).then((_) {}, onError: (_) {}),
        child: packs.when(
          skipLoadingOnRefresh: true,
          loading: () => const LoadingList(),
          error: (e, _) => ErrorView(
            message: e is ApiException ? e.message : 'No se pudieron cargar los paquetes',
            onRetry: () => ref.invalidate(packsProvider),
          ),
          data: (lista) => lista.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 80),
                    EmptyView(
                      icon: Icons.inventory_2_outlined,
                      title: 'Sin paquetes',
                      message: 'Junta varios beats con un precio especial con el botón de abajo',
                    ),
                  ],
                )
              // Teléfono: una columna. Horizontal o tablet: cuadrícula.
              : LayoutBuilder(
                  builder: (_, c) => GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: Pantalla.columnas(c.maxWidth, minimo: 380),
                      mainAxisExtent: 104,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: lista.length,
                    itemBuilder: (_, i) => _PackCard(
                      pack: lista[i],
                      onTap: () => _abrir(context, ref, lista[i]),
                      onEliminar: () => _eliminar(context, ref, lista[i]),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.pack, required this.onTap, required this.onEliminar});

  final Pack pack;
  final VoidCallback onTap;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.surface,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CoverImage(url: pack.imagenUrl, size: 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pack.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${pack.beats.length} beat(s) · ${formatMoney(pack.precio)}',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  if (pack.ahorro > 0)
                    Text(
                      'Ahorro ${formatMoney(pack.ahorro)}',
                      style: const TextStyle(color: AppColors.success, fontSize: 12),
                    ),
                ],
              ),
            ),
            IconButton(tooltip: 'Eliminar', icon: const Icon(Icons.delete_outline), onPressed: onEliminar),
          ],
        ),
      ),
    ),
  );
}

/// Alta o edición de un paquete. Los datos y los beats se guardan en una sola
/// transacción en la API; la portada se sube después con carga reanudable.
class PackForm extends ConsumerStatefulWidget {
  const PackForm({super.key, this.pack});

  final Pack? pack;

  @override
  ConsumerState<PackForm> createState() => _PackFormState();
}

class _PackFormState extends ConsumerState<PackForm> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.pack?.nombre);
  late final _precio = TextEditingController(text: widget.pack?.precio.toString());
  late final _descripcion = TextEditingController(text: widget.pack?.descripcion);
  late final List<Beat> _beats = [...?widget.pack?.beats];
  File? _portada;
  bool _guardando = false;

  /// Una clave por alta: si se reintenta tras un corte, no se crea otro paquete.
  final _clave = nuevaClaveIdempotencia();

  num get _sumaSeparado => _beats.fold<num>(0, (s, b) => s + b.precio);

  @override
  void dispose() {
    for (final c in [_nombre, _precio, _descripcion]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _elegirBeats() async {
    final elegidos = await showModalBottomSheet<List<Beat>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: Pantalla.anchoLectura),
      builder: (_) => _SelectorBeats(iniciales: _beats),
    );
    if (elegidos != null) {
      setState(
        () => _beats
          ..clear()
          ..addAll(elegidos),
      );
    }
  }

  Future<void> _elegirPortada() async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galería'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (src == null) return;
    try {
      final x = await ref
          .read(appLockProvider.notifier)
          .runWithoutLock(
            () => ImagePicker().pickImage(source: src, maxWidth: 1080, maxHeight: 1080, imageQuality: 85),
          );
      if (x == null) return;
      final file = File(x.path);
      validarArchivo(x.path, await file.length(), audio: false);
      setState(() => _portada = file);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, type: SnackType.error);
    } on PlatformException {
      if (mounted) showAppSnack(context, 'Da permiso de cámara o fotos en los ajustes', type: SnackType.error);
    }
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    if (_guardando || !_form.currentState!.validate()) return;
    if (_beats.isEmpty) {
      showAppSnack(context, 'Elige al menos un beat para el paquete', type: SnackType.error);
      return;
    }
    setState(() => _guardando = true);

    final datos = PackInput(
      nombre: _nombre.text,
      precio: num.parse(_precio.text.trim()),
      descripcion: _descripcion.text,
      beatIds: [for (final b in _beats) b.id],
      imagenUrl: widget.pack?.imagenUrl,
    );
    final repo = ref.read(adminRepositoryProvider);
    try {
      final id = widget.pack == null ? await repo.createPack(datos, clave: _clave) : widget.pack!.id;
      if (widget.pack != null) await repo.updatePack(id, datos);

      if (_portada != null) {
        await ref
            .read(transferManagerProvider.notifier)
            .subir(
              archivo: _portada!,
              bucket: 'beats-images',
              mime: validarArchivo(_portada!.path, await _portada!.length(), audio: false),
              titulo: 'Portada del paquete "${datos.nombre.trim()}"',
              destino: DestinoSubida.pack(id),
            );
      }
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      showAppSnack(
        context,
        _portada != null ? 'Paquete guardado. La portada se sube en segundo plano.' : 'Paquete guardado',
        type: SnackType.success,
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) {
        showAppSnack(
          context,
          e.sinRed ? '${e.message} Vuelve a tocar Guardar: no se duplicará.' : e.message,
          type: SnackType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final precio = num.tryParse(_precio.text.trim());
    final ahorro = precio == null ? null : _sumaSeparado - precio;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.pack == null ? 'Nuevo paquete' : 'Editar paquete',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nombre,
                enabled: !_guardando,
                maxLength: 150,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nombre', counterText: ''),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Mínimo 2 caracteres' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _precio,
                enabled: !_guardando,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Precio del paquete (MXN)'),
                validator: (v) {
                  final n = num.tryParse(v?.trim() ?? '');
                  return (n == null || n < 0 || n.isNaN || n > 1000000) ? 'Precio no válido' : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descripcion,
                enabled: !_guardando,
                minLines: 2,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text('Beats (${_beats.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  TextButton.icon(
                    onPressed: _guardando ? null : _elegirBeats,
                    icon: const Icon(Icons.playlist_add),
                    label: Text(_beats.isEmpty ? 'Elegir beats' : 'Cambiar'),
                  ),
                ],
              ),
              if (_beats.isEmpty)
                const Text('Aún no hay beats en el paquete', style: TextStyle(color: AppColors.textMuted))
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final b in _beats)
                      InputChip(
                        label: Text(b.nombre),
                        onDeleted: _guardando ? null : () => setState(() => _beats.remove(b)),
                      ),
                  ],
                ),
              if (_beats.isNotEmpty && ahorro != null) ...[
                const SizedBox(height: 8),
                Text(
                  ahorro > 0
                      ? 'Por separado cuestan ${formatMoney(_sumaSeparado)}: el cliente ahorra ${formatMoney(ahorro)}.'
                      : 'Por separado cuestan ${formatMoney(_sumaSeparado)}: el paquete no ofrece ahorro.',
                  style: TextStyle(color: ahorro > 0 ? AppColors.success : AppColors.error, fontSize: 13),
                ),
              ],
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.image_outlined, color: AppColors.primary),
                title: Text(
                  _portada != null
                      ? p.basename(_portada!.path)
                      : widget.pack?.imagenUrl != null
                      ? 'Portada actual (toca para reemplazar)'
                      : 'Elegir portada (JPG/PNG/WebP, máx. 2 MB)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Icon(
                  _portada != null || widget.pack?.imagenUrl != null ? Icons.check_circle : Icons.upload_file,
                  color: _portada != null || widget.pack?.imagenUrl != null ? AppColors.success : AppColors.textMuted,
                ),
                onTap: _guardando ? null : _elegirPortada,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _guardando ? null : _guardar,
                icon: _guardando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_guardando ? 'Guardando...' : 'Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lista del catálogo con búsqueda y casillas para armar el paquete.
class _SelectorBeats extends ConsumerStatefulWidget {
  const _SelectorBeats({required this.iniciales});

  final List<Beat> iniciales;

  @override
  ConsumerState<_SelectorBeats> createState() => _SelectorBeatsState();
}

class _SelectorBeatsState extends ConsumerState<_SelectorBeats> {
  late final Map<String, Beat> _sel = {for (final b in widget.iniciales) b.id: b};
  final _scroll = ScrollController();
  Timer? _debounce;
  BeatsFilter _filtro = const BeatsFilter();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) ref.read(beatsPagerProvider(_filtro).notifier).cargarMas();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(beatsPagerProvider(_filtro));
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                textInputAction: TextInputAction.search,
                onChanged: (t) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 400), () {
                    if (mounted) setState(() => _filtro = _filtro.copyWith(search: t));
                  });
                },
                decoration: const InputDecoration(
                  hintText: 'Buscar beat por nombre o género',
                  prefixIcon: Icon(Icons.search),
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            Expanded(
              child: lista.when(
                loading: () => const LoadingList(),
                error: (e, _) => ErrorView(
                  message: e is ApiException ? e.message : 'No se pudo cargar el catálogo',
                  onRetry: () => ref.invalidate(beatsPagerProvider(_filtro)),
                ),
                data: (l) => ListView.builder(
                  controller: _scroll,
                  itemCount: l.beats.length + 1,
                  itemBuilder: (_, i) {
                    if (i == l.beats.length) {
                      return PieDeLista(
                        cargando: l.cargandoMas,
                        hayMas: l.hayMas,
                        total: l.total,
                        error: l.errorAlCargarMas,
                        onReintentar: () => ref.read(beatsPagerProvider(_filtro).notifier).cargarMas(),
                      );
                    }
                    final b = l.beats[i];
                    return CheckboxListTile(
                      value: _sel.containsKey(b.id),
                      activeColor: AppColors.primary,
                      checkColor: Colors.black,
                      secondary: CoverImage(url: b.imagenUrl, size: 44),
                      title: Text(b.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        '${b.genero} · ${formatMoney(b.precio)}',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                      onChanged: (v) => setState(() => v == true ? _sel[b.id] = b : _sel.remove(b.id)),
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, _sel.values.toList()),
                    child: Text('Listo (${_sel.length} seleccionados)'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
