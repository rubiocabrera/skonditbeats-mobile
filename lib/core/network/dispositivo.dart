import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

Future<String>? _nombre;

/// Nombre con el que este celular aparece en "Sesiones abiertas", p. ej.
/// "HUAWEI FRL-L23 - Android 10". Se manda en la cabecera X-Dispositivo.
Future<String> nombreDispositivo() => _nombre ??= _leerNombre();

Future<String> _leerNombre() async {
  var nombre = 'App SkonditBeats';
  try {
    final info = DeviceInfoPlugin();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final a = await info.androidInfo;
      final marca = a.manufacturer.toUpperCase();
      final modelo = a.model.toUpperCase().startsWith(marca) ? a.model : '$marca ${a.model}';
      nombre = '$modelo - Android ${a.version.release}';
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final i = await info.iosInfo;
      nombre = '${i.utsname.machine} - iOS ${i.systemVersion}';
    }
  } catch (_) {
    // Sin el nombre del equipo la sesión sigue funcionando.
  }
  // Las cabeceras HTTP solo admiten ASCII.
  return nombre.replaceAll(RegExp(r'[^\x20-\x7E]'), '').trim();
}
