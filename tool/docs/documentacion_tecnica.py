"""Documentación técnica de SkonditBeats Mobile (Word, mismo formato que los informes de prácticas).

    python tool/docs/documentacion_tecnica.py
    powershell -ExecutionPolicy Bypass -File tool/p11/word_pdf.ps1 "<ruta .docx>"   # índice + PDF

Lee las mediciones de tool/region/resultados.csv (tool/region/medir_region.ps1).
"""
import csv
import math
import re
import statistics
from collections import defaultdict
from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor
from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
CARPETA = Path(r'D:\Flutter\DOCUMENTACION TECNICA - SkonditBeats')
PLANTILLA = Path(r'D:\Flutter\PRACTICA 8 - DMI\Practica 8 - Pruebas de caja negra - Orlando Rubio Cabrera.docx')
SALIDA = CARPETA / 'Documentacion tecnica - SkonditBeats Mobile - Orlando Rubio Cabrera.docx'
REPO = 'https://github.com/rubiocabrera/skonditbeats-mobile'

AZUL = RGBColor(0x1F, 0x3A, 0x5F)
ROJO = RGBColor(0xA6, 0x1B, 0x1B)
VERDE = RGBColor(0x2F, 0x7D, 0x4A)
GRIS = RGBColor(0x59, 0x59, 0x59)
ANCHO = 9360

# Funciones de formato del informe de la Práctica 11 (doc, par, h1, tabla, ficha, codigo, ...).
_src = (RAIZ / 'tool/p11/informe.py').read_text(encoding='utf-8')
_bloque = _src.split('# ── Documento a partir de la plantilla')[1].split('# Atajos a los datos medidos')[0]
exec(_bloque.split('\n', 1)[1])

# ── Datos medidos ──────────────────────────────────────────────────────────────
MED = defaultdict(list)
csv_region = RAIZ / 'tool/region/resultados.csv'
if csv_region.exists():
    with open(csv_region, encoding='utf-8-sig') as f:
        for r in csv.DictReader(f):
            MED[(r['etiqueta'], r['recurso'])].append(r)


def mediana(etiqueta, recurso, campo):
    v = [float(r[campo]) for r in MED.get((etiqueta, recurso), [])]
    return round(statistics.median(v)) if v else None


ETQ = next(iter({e for e, _ in MED}), 'PC-actual')
USD_MXN = 18.5  # tipo de cambio supuesto para la estimación

# Tamaños medidos en producción (24/11/2026).
TAM = [
    ('Página de 20 beats (`GET /api/beats?limit=20`)', 3.2 * 1024),
    ('Paquetes (`GET /api/packs`)', 1.5 * 1024),
    ('Arranque de reproducción (primer bloque de audio)', 256 * 1024),
    ('Audio completo, mediana del catálogo', 7255 * 1024),
    ('Audio completo, máximo permitido', 10 * 1024 * 1024),
]
REDES = [('2G/EDGE', 0.2), ('3G', 1.5), ('4G/LTE', 10), ('Wi-Fi', 50)]


def tiempo(bytes_, mbps):
    s = bytes_ * 8 / (mbps * 1_000_000)
    return f'{s * 1000:.0f} ms' if s < 1 else f'{s:.1f} s'


# ═════════════════════════════════════════════════════════════════════════════
# Portada
# ═════════════════════════════════════════════════════════════════════════════
for _ in range(4):
    doc.add_paragraph()
par('Desarrollo Móvil Integral', tam=16, color=AZUL, alin=WD_ALIGN_PARAGRAPH.CENTER)
par('Documentación técnica', tam=26, negrita=True, color=AZUL, alin=WD_ALIGN_PARAGRAPH.CENTER)
par('SkonditBeats Mobile: arquitectura, operación, red, costos y pruebas', tam=16, color=AZUL,
    alin=WD_ALIGN_PARAGRAPH.CENTER)
par('Versión 1.1 · App Flutter + API Fastify + PostgreSQL (Neon)', tam=12, color=AZUL, alin=WD_ALIGN_PARAGRAPH.CENTER)
doc.add_paragraph()
for linea in ('Alumno: Orlando Rubio Cabrera', 'Docente: MANUEL CONTRERAS CASTILLO', 'Grupo: IDGS16',
              'Fecha: 24 de noviembre de 2026', f'Repositorio: {REPO}'):
    par(linea, tam=12, alin=WD_ALIGN_PARAGRAPH.CENTER)
salto()
par('Índice', tam=16, negrita=True, color=AZUL)
campo_toc()
salto()

# ═════════════════════════════════════════════════════════════════════════════
h1('1. Descripción general')
par('SkonditBeats Mobile es la aplicación Android (Flutter) de la tienda de beats SkonditBeats. Comparte la API REST, '
    'la base de datos y el almacenamiento de archivos con la versión web (Angular), por lo que una compra, un ticket o '
    'un cambio de rol hecho en cualquiera de los dos clientes se refleja en el otro.')
ficha([
    ('Plataforma', 'Android 10 o superior (minSdk 29); probado en HUAWEI FRL-L23, Android 10. iOS compila pero no se ha publicado.'),
    ('Roles', 'CLIENTE (tienda, carrito, pago simulado, tickets), ADMIN (catálogo, paquetes, usuarios, tickets, reportes, auditoría) y SUPER_ADMIN (además gestiona administradores).'),
    ('Repositorios', 'App: rubiocabrera/skonditbeats-mobile · API: OrlaRC/skonditbeats-backend · Web: OrlaRC/skonditbeats-frontend'),
    ('Producción', 'API: https://skonditbeats-backend.vercel.app/api (la app la usa por defecto, Env.apiUrl).'),
    ('Versión de la app', '1.0.0+1 (pubspec.yaml)'),
])

# ═════════════════════════════════════════════════════════════════════════════
h1('2. Arquitectura')
h2('2.1 Arquitectura del sistema')
par('Es una arquitectura **cliente-servidor de tres capas** con la lógica de negocio en una API REST sin estado '
    'desplegada como función serverless:')
tabla(['Capa', 'Componente', 'Tecnología', 'Ubicación'], [
    ['Presentación', 'App móvil', 'Flutter 3 / Dart 3.12, Material 3', 'Celular del usuario'],
    ['Presentación', 'Sitio web', 'Angular 21 (SSR), PrimeNG', 'Vercel (CDN global)'],
    ['Lógica', 'API REST', 'Node.js + Fastify 5 + TypeScript, JWT', 'Vercel Functions, región iad1 (Washington D.C., EUA)'],
    ['Datos', 'Base de datos', 'PostgreSQL 18 (Neon, serverless)', 'AWS us-east-1 (N. Virginia, EUA)'],
    ['Datos', 'Archivos (audio, portadas, avatares)', 'Supabase Storage (S3) + CDN Cloudflare', 'Origen Supabase; se sirve desde el nodo Cloudflare más cercano'],
    ['Servicios', 'Correo (OTP)', 'Brevo API (SMTP transaccional)', 'Servicio externo'],
    ['Servicios', 'Identidad Google', 'OAuth 2.0 (google-auth-library)', 'Servicio externo'],
], [1.0, 1.55, 2.2, 1.75])
par('La API y la base están en la misma zona (este de EUA): cada consulta a la base tarda unos milisegundos y la '
    'latencia que percibe el usuario es la de su red hasta Vercel.')
h2('2.2 Arquitectura de la app')
par('La app sigue una **arquitectura limpia organizada por funcionalidad** (feature-first). Cada módulo de '
    '`lib/features/` tiene tres capas, y `lib/core/` concentra lo compartido:')
tabla(['Capa', 'Responsabilidad', 'Ejemplos'], [
    ['domain', 'Modelos inmutables y reglas puras, sin Flutter ni red', 'Beat, Pack, User, CartItem, Transferencia'],
    ['data', 'Repositorios (HTTP con Dio) y DAOs (SQLite con sqflite)', 'CatalogRepository, AdminRepository, SesionesRepository, CartDao'],
    ['presentation', 'Pantallas, widgets y controladores de estado (Riverpod)', 'StoreScreen, PacksAdminScreen, AuthController'],
    ['core', 'Red, rutas, tema, seguridad, almacenamiento seguro, utilidades', 'api_client.dart, app_router.dart, responsive.dart'],
], [1.1, 2.9, 2.5])
tabla(['Aspecto', 'Solución'], [
    ['Estado', 'flutter_riverpod 3 (Provider, Notifier, AsyncNotifier, FutureProvider)'],
    ['Navegación', 'go_router 18 con redirección por sesión, bloqueo biométrico y rol'],
    ['HTTP', 'Dio 5 con interceptores: token Bearer, cabecera X-Dispositivo, reintentos con backoff exponencial y jitter, aviso de sesión vencida (401)'],
    ['Persistencia local', 'sqflite (carrito, historial de accesos, cola de transferencias); flutter_secure_storage (token y usuario, cifrados con Keystore)'],
    ['Multimedia', 'just_audio + audio_service (segundo plano y controles en pantalla de bloqueo)'],
    ['Transferencias', 'Subida reanudable TUS y descarga reanudable con Range; continúan al volver la red'],
    ['Seguridad', 'local_auth (biometría), FLAG_SECURE en pantallas sensibles, validación de entradas'],
], [1.4, 5.1])

# ═════════════════════════════════════════════════════════════════════════════
h1('3. API REST')
par('Todas las rutas cuelgan de `/api`. Las que dicen **JWT** exigen `Authorization: Bearer <token>`; la API vuelve a '
    'leer el rol, el estado de la cuenta y la sesión en cada petición, así que un cambio aplica de inmediato.')
tabla(['Módulo', 'Rutas principales', 'Acceso'], [
    ['auth', 'POST /auth/register, /auth/login, /auth/verify-otp, /auth/logout · GET /auth/me, /auth/google', 'Público / JWT'],
    ['sesiones (nuevo)', 'GET /sesiones · DELETE /sesiones/:id · POST /sesiones/cerrar-otras', 'JWT'],
    ['beats', 'GET /beats (paginado, filtros), GET /beats/:id · POST, PUT, DELETE (baja lógica)', 'Público / ADMIN'],
    ['packs', 'GET /packs, /packs/:id · POST (idempotente), PUT, PUT /:id/imagen, DELETE (baja lógica)', 'Público / ADMIN'],
    ['users', 'GET, POST, PUT /users/:id, /:id/rol, /:id/password · DELETE /users/:id (nuevo)', 'ADMIN (admins: SUPER_ADMIN)'],
    ['orders', 'POST /orders (idempotente), GET /orders/mis-compras', 'JWT'],
    ['contact', 'Tickets: alta, respuestas, prioridad, asignación, devolución, no leídos', 'Público / JWT / ADMIN'],
    ['profile', 'GET, PUT /profile, PUT /profile/password, PUT /profile/foto', 'JWT'],
    ['uploads', 'POST /uploads/signed-url (URL firmada de Supabase Storage)', 'JWT'],
    ['stats, audit', 'GET /stats (reportes), GET /audit (bitácora)', 'ADMIN'],
    ['skondit', '/skondit/* para phone_app y smart_tv_pwa (clave de dispositivo X-Skondit-Key)', 'Clave'],
], [1.15, 4.15, 1.2], tam=9)

h1('4. Modelo de datos')
par('PostgreSQL relacional con integridad referencial. Esquema completo en `api/db/esquema.sql`; los cambios se '
    'aplican con migraciones idempotentes en `api/db/migraciones/`.')
tabla(['Tabla', 'Contenido', 'Notas'], [
    ['users', 'Cuentas, rol, permisos, bloqueo por intentos', 'eliminado_at (nuevo): cuenta dada de baja'],
    ['sesiones (nueva)', 'Una fila por inicio de sesión: dispositivo, IP, último uso, expiración, revocación', 'El JWT lleva su id en jti'],
    ['otp_codes', 'Códigos de verificación de un solo uso (10 min)', 'Se borran en cascada con el usuario'],
    ['beats', 'Catálogo; activo = baja lógica', 'client_ref UNIQUE (idempotencia)'],
    ['packs / pack_beats', 'Paquetes y sus beats', 'client_ref UNIQUE (nuevo)'],
    ['orders / order_items', 'Compras completadas', 'user_id RESTRICT: una venta nunca se borra'],
    ['pack_intercambios', 'Cambios de beat dentro de un paquete comprado', ''],
    ['contact_messages / contact_replies', 'Tickets de la mesa de ayuda y su conversación', 'Folio, prioridad, asignación'],
    ['bitacora', 'Auditoría: usuario, acción, detalle, IP, fecha', ''],
], [1.8, 3.0, 1.7], tam=9)
par('En el celular, SQLite guarda el carrito, el historial local de accesos y la cola de subidas/descargas, de modo que '
    'sobreviven a un cierre de la app o a un corte de red.')

# ═════════════════════════════════════════════════════════════════════════════
h1('5. Sesiones y acceso desde varios dispositivos')
par('Antes de esta versión el token JWT (7 días) no tenía estado: la cuenta podía estar abierta en dispositivos '
    'ilimitados, "Cerrar sesión" solo dejaba un registro en la bitácora y el token seguía sirviendo hasta caducar. '
    'Ahora cada inicio de sesión crea una fila en `sesiones` y el token incluye su id (`jti`).')
tabla(['Situación', 'Comportamiento actual'], [
    ['Iniciar sesión con la cuenta ya abierta en otro equipo', 'Se permite (como la web). La respuesta trae `otras_sesiones` y la app avisa: "Tu cuenta también está abierta en otro dispositivo" con botón Ver.'],
    ['Cerrar sesión', 'Revoca la sesión de ese dispositivo: su token deja de servir al instante (401).'],
    ['Ver dónde está abierta la cuenta', 'Perfil → Sesiones abiertas: dispositivo (p. ej. "HUAWEI FRL-L23 - Android 10"), IP y último uso.'],
    ['Celular perdido o equipo prestado', 'Cerrar esa sesión o "Cerrar las otras N sesiones".'],
    ['Cambiar la propia contraseña', 'Se cierran todas las demás sesiones.'],
    ['El admin cambia la contraseña, desactiva o elimina la cuenta', 'Se cierran todas las sesiones de esa cuenta.'],
    ['Token emitido antes del cambio (sin jti)', 'Sigue valiendo hasta caducar (máx. 7 días) para no expulsar a nadie al desplegar.'],
], [2.2, 4.3], tam=9)
par('La verificación se hace en la misma consulta que ya leía el rol (una sola ida a la base) y el último uso se '
    'actualiza como máximo cada 5 minutos para no escribir en cada petición.')

h1('6. Administración de cuentas')
tabla(['Acción', 'Efecto', 'Reversible'], [
    ['Desactivar cuenta', 'No puede entrar; sus sesiones se cierran. Datos intactos.', 'Sí (Reactivar)'],
    ['Eliminar cuenta (nuevo)', 'Sin compras: se borra la fila. Con compras: se anonimiza (nombre "Cuenta eliminada", correo inválido, sin teléfono, foto ni contraseña utilizable) para que las ventas sigan cuadrando. Sus tickets quedan sin datos personales.', 'No'],
], [1.5, 4.0, 1.0], tam=9)
vinetas([
    'Confirmación escribiendo **ELIMINAR**; el admin no puede eliminarse a sí mismo.',
    'Un ADMIN elimina clientes; solo el SUPER_ADMIN elimina administradores.',
    'Queda en la bitácora como BAJA_DEFINITIVA_USUARIO.',
])

h1('7. Gestión de paquetes')
par('La API ya permitía crear paquetes, pero la app no tenía pantalla. El menú del administrador incluye ahora '
    '**Gestor de paquetes**: lista (cuadrícula en pantallas anchas), alta, edición y baja lógica.')
vinetas([
    'Selector de beats del catálogo con búsqueda y paginación; muestra cuánto cuestan por separado y el ahorro.',
    'Portada con cámara o galería (JPG/PNG/WebP, máx. 2 MB), subida reanudable en segundo plano.',
    'Alta idempotente (Idempotency-Key): si se corta la red y se toca Guardar otra vez, no se duplica.',
    'La API valida nombre (2–150), precio (0–1 000 000), 1–100 beats sin repetir y con id UUID; un beat inexistente responde 400.',
])

# ═════════════════════════════════════════════════════════════════════════════
h1('8. Red: conectividad y ancho de banda')
h2('8.1 Redes que acepta')
par('La app y la API solo necesitan **HTTPS (TCP 443)** hacia `skonditbeats-backend.vercel.app` y '
    '`*.supabase.co`, con TLS 1.2/1.3 sobre IPv4 o IPv6. Por eso funcionan en cualquier red con salida a internet:')
tabla(['Red', 'Soporte', 'Observaciones'], [
    ['Wi-Fi doméstica o pública', 'Sí', 'Un portal cautivo debe aceptarse primero (la app muestra "Sin conexión" mientras tanto).'],
    ['Datos móviles 3G / 4G / 5G', 'Sí', 'connectivity_plus detecta el cambio de red; subidas y descargas se reanudan.'],
    ['2G / EDGE', 'Parcial', 'Navegar y comprar sí; reproducir audio completo no es práctico (ver 8.2).'],
    ['Ethernet, hotspot, VPN', 'Sí', 'Basta con que la VPN permita HTTPS.'],
    ['Roaming en otro país', 'Sí', 'No hay restricciones por país (ver sección 9).'],
    ['Redes que bloquean *.vercel.app o *.supabase.co', 'No', 'Algunas redes corporativas o escolares con filtrado de dominios.'],
], [1.9, 0.8, 3.8], tam=9)
h2('8.2 Ancho de banda necesario')
par('Tamaños medidos en producción y tiempo teórico de transferencia (sin latencia) a velocidades típicas:')
tabla(['Recurso', 'Tamaño'] + [n for n, _ in REDES],
      [[r, f'{b / 1024:,.1f} KB' if b < 1024 * 1024 else f'{b / 1024 / 1024:.1f} MB'] + [tiempo(b, m) for _, m in REDES]
       for r, b in TAM], [2.3, 0.8, 0.85, 0.85, 0.85, 0.85], tam=8.5)
vinetas([
    'La API envía respuestas pequeñas (3 KB por página de catálogo): la experiencia depende más de la **latencia** que del ancho de banda.',
    'El audio se reproduce mientras se descarga: basta el primer bloque para empezar. Para escuchar sin cortes se recomiendan **1 Mbps o más** (3G en adelante).',
    'Límites de la app: 8 s para conectar, 20 s por respuesta, hasta 2 reintentos automáticos solo ante fallos transitorios (sin red, timeout, 502/503/504).',
])

# ═════════════════════════════════════════════════════════════════════════════
h1('9. Regiones y uso fuera de México')
h2('9.1 Dónde corre cada parte')
par('La función de la API corre solo en **iad1** (este de EUA), junto a la base en us-east-1. El usuario se conecta '
    'al nodo de borde de Vercel más cercano (más de 100 en el mundo) y de ahí la petición viaja por la red de Vercel '
    'a iad1. Los audios y portadas los entrega el nodo de Cloudflare más cercano. No hay bloqueo por país.')
if MED:
    h2('9.2 Medición desde la ubicación actual')
    filas = []
    for rec, nombre in (('health', 'Salud de la API (sin base)'), ('beats_20', 'Página de 20 beats'),
                        ('packs', 'Paquetes'), ('audio_mp3', 'Primer bloque de audio (256 KB)')):
        if MED.get((ETQ, rec)):
            filas.append([nombre, str(mediana(ETQ, rec, 'tcp_ms')), str(mediana(ETQ, rec, 'ttfb_ms')),
                          str(mediana(ETQ, rec, 'total_ms')), MED[(ETQ, rec)][0]['borde'][:24]])
    tabla(['Recurso', 'TCP (ms)', 'Primer byte (ms)', 'Total (ms)', 'Nodo que atendió'], filas,
          [2.2, 0.8, 1.1, 0.9, 1.5], tam=9)
    par(f'Mediana de {len(MED[(ETQ, "health")])} rondas, 24/11/2026, desde Querétaro. "sfo1" es el borde de Vercel; '
        '"QRO" es Cloudflare Querétaro.', tam=9, color=GRIS)
h2('9.3 Estimación desde otras regiones')
base = mediana(ETQ, 'beats_20', 'ttfb_ms') or 370
par('El tiempo de respuesta se compone del tiempo de la función (constante) más el viaje del nodo de borde a iad1. '
    'Estimación con latencias típicas entre regiones:')
tabla(['Región del usuario', 'RTT borde → iad1', 'Respuesta estimada', 'Uso'], [
    ['México / EUA', '30–70 ms', f'≈ {base} ms (medido)', 'Óptimo'],
    ['Canadá, Centroamérica, Caribe', '30–80 ms', f'≈ {base}–{base + 40} ms', 'Óptimo'],
    ['Europa', '80–110 ms', f'≈ {base + 60}–{base + 110} ms', 'Bueno'],
    ['Sudamérica', '110–160 ms', f'≈ {base + 100}–{base + 160} ms', 'Bueno'],
    ['Asia, Oceanía, África', '180–260 ms', f'≈ {base + 200}–{base + 300} ms', 'Aceptable'],
], [2.0, 1.4, 1.7, 1.4], tam=9)
par('En todos los casos la respuesta queda muy por debajo del límite de 8 s + 20 s de la app: **la app funciona en '
    'cualquier país**. Para medirlo de verdad, conectar ProtonVPN a otro país y correr '
    '`tool/region/medir_region.ps1 -Etiqueta "<país>"`; los resultados se acumulan en `tool/region/resultados.csv`.')
h2('9.4 Revisión del código para uso internacional')
tabla(['Aspecto', 'Estado', 'Detalle'], [
    ['Teléfono', 'Corregido', 'Antes solo 10–13 dígitos sin "+": "+34 612 345 678" se rechazaba. Ahora formato E.164 (8–15 dígitos, +lada y separadores) y se guarda normalizado.'],
    ['Fechas y horas', 'Correcto', 'La API guarda y responde en UTC; la app convierte a la zona horaria del teléfono (toLocal).'],
    ['Moneda', 'Correcto', 'Precios en MXN, indicado siempre ("$500 MXN"); el pago es simulado y no depende del país.'],
    ['Correo OTP e inicio con Google', 'Correcto', 'Servicios globales; no dependen de la región.'],
    ['Datos en roaming', 'Correcto', 'Respuestas pequeñas; audio reanudable si la red cambia.'],
    ['Idioma', 'Limitación', 'La interfaz solo está en español.'],
], [1.6, 0.9, 4.0], tam=9)

# ═════════════════════════════════════════════════════════════════════════════
h1('10. Diseño adaptable (responsive)')
par('La app sigue los puntos de corte de Material 3 (`lib/core/widgets/responsive.dart`):')
tabla(['Clase', 'Ancho', 'Dispositivo', 'Adaptación'], [
    ['Compacta', '< 600 dp', 'Teléfono vertical', 'Una columna, barra de navegación inferior.'],
    ['Mediana', '600–839 dp', 'Teléfono horizontal, tablet chica, plegable', 'Riel de navegación lateral (cliente); contenido centrado.'],
    ['Expandida', '≥ 840 dp', 'Tablet, Chromebook', 'Contenido limitado a 960 dp (listas) o 720 dp (formularios y textos); paquetes en cuadrícula de 2–4 columnas.'],
], [1.0, 0.9, 1.9, 2.7], tam=9)
vinetas([
    '`AnchoMaximo` envuelve el cuerpo de las 17 pantallas para que el contenido no se estire en pantallas anchas.',
    'Login, registro, OTP y bloqueo ya usaban LayoutBuilder; las hojas inferiores se limitan a 720 dp.',
    'Probado con pruebas de widget a 360 dp y 1 280 dp.',
])

h1('11. Tareas programadas y en segundo plano')
tabla(['Tarea', 'Dónde', 'Frecuencia', 'Qué hace'], [
    ['Avisos de tickets (app cerrada)', 'WorkManager (Android)', 'Cada 15 min (mínimo de Android), solo con red', 'Consulta /contact/no-leidos y muestra una notificación por novedad.'],
    ['Avisos de tickets (app abierta)', 'Timer.periodic', 'Cada 30 s mientras hay sesión', 'Actualiza las insignias y notifica.'],
    ['Reanudar transferencias', 'Eventos de conectividad y de ciclo de vida', 'Al volver la red o la app', 'Continúa subidas TUS y descargas Range pendientes.'],
    ['Bloqueo por inactividad', 'AppLifecycleListener', 'Al volver de segundo plano', 'Pide biometría si pasó el tiempo de inactividad.'],
    ['Cuenta regresiva del OTP', 'Timer.periodic', 'Cada 1 s en la pantalla OTP', 'Habilita "Reenviar código".'],
    ['Caducidad de OTP y sesiones', 'API (perezosa)', 'Se evalúa en cada petición', 'Los registros vencidos se ignoran; no hay cron en el servidor.'],
], [1.6, 1.4, 1.5, 2.0], tam=8.5)
par('Mejora sugerida: un Vercel Cron diario que borre sesiones y códigos OTP vencidos (hoy solo se ignoran).', tam=9, color=GRIS)

# ═════════════════════════════════════════════════════════════════════════════
h1('12. Pruebas automatizadas')
tabla(['Suite', 'Pruebas', 'Resultado', 'Duración'], [
    ['App Flutter (unitarias, widget, caja blanca, AUT-01…06)', '201', '201/201', '≈ 11 s'],
    ['API contra PostgreSQL local (skondit_test)', '117', '117/117', '68 s'],
    ['API contra Neon (base skondit_test, conexión directa)', '116', '116/116', '228 s'],
], [3.4, 0.8, 1.0, 1.3], tam=9)
h2('12.1 ¿Neon aguanta pruebas automáticas?')
par('**Sí.** La suite completa (116 pruebas, que en cada archivo borran y recrean el esquema) pasó contra Neon en '
    'una base separada de la de producción. Hallazgos:')
vinetas([
    'Tarda 3.4 veces más que en local por la latencia de red (~70 ms por consulta); sigue siendo apto para CI.',
    'Debe usarse la **conexión directa** (host sin "-pooler"). Con el pooler (PgBouncer en modo transacción), el '
    '`set_config(\'search_path\', \'\')` del esquema se queda en una conexión compartida y las pruebas fallan con '
    '"relation does not exist".',
    'Lo ideal en CI es una **rama de Neon** por corrida (copia instantánea, se borra al terminar), para no compartir la base de pruebas.',
    'El plan gratuito da 100 CU-hora al mes por proyecto: una corrida de ~4 min a 0.25 CU consume ≈ 0.02 CU-hora.',
])

h2('12.2 Prueba en el dispositivo (HUAWEI FRL-L23, Android 10)')
par('Con la app conectada a la API local por USB se recorrieron los flujos nuevos. Defectos encontrados y corregidos:')
tabla(['Defecto', 'Causa', 'Solución aplicada'], [
    ['Ninguna baja funcionaba desde la app (beats, paquetes, tickets, sesiones): "Revisa los datos e intenta de nuevo"',
     'Dio enviaba Content-Type: application/json en los DELETE sin cuerpo y Fastify respondía 400 FST_ERR_CTP_EMPTY_JSON_BODY',
     'La app ya no declara JSON si no hay cuerpo, y la API acepta un JSON vacío como "sin cuerpo" (prueba nueva en la API)'],
    ['Error de Flutter al confirmar "Eliminar cuenta"',
     'El controlador del campo se desechaba durante la animación de cierre del diálogo',
     'El diálogo es un widget con estado que desecha su controlador al destruirse'],
    ['Diálogo de baja desbordado con el teclado abierto', 'Contenido sin scroll', 'SingleChildScrollView en el contenido'],
    ['Orden variable de paquetes con la misma fecha', 'Orden solo por created_at', 'Desempate por nombre'],
], [2.2, 2.2, 2.1], tam=8.5)
par('Resultado: aviso de otra sesión al entrar, lista de sesiones, cierre remoto (el token de la otra sesión pasa a 401), '
    'logout que revoca, alta de paquete con cálculo de ahorro, baja de cuenta sin compras (borrada) y con compras '
    '(anonimizada), cuadrícula de paquetes y riel lateral en horizontal: todo correcto.')

# ═════════════════════════════════════════════════════════════════════════════
h1('13. Costos')
par(f'Estimación con precios publicados en noviembre de 2026 y tipo de cambio supuesto de **1 USD = {USD_MXN} MXN**. '
    'Los planes cambian: confirmar en cada sitio antes de contratar.', tam=10, color=GRIS)
h2('13.1 Operación actual (proyecto académico)')
tabla(['Servicio', 'Plan', 'Incluye', 'Costo mensual'], [
    ['Vercel (API y web)', 'Hobby', '1 M invocaciones/mes; uso no comercial', '$0'],
    ['Neon (PostgreSQL)', 'Free', '100 CU-hora y 1 GB por proyecto', '$0'],
    ['Supabase (Storage)', 'Free', '1 GB de archivos, ~5 GB de transferencia', '$0'],
    ['Brevo (correo OTP)', 'Free', '300 correos/día', '$0'],
    ['GitHub + Actions', 'Público', 'CI sin límite en repos públicos', '$0'],
    ['Total', '', '', '$0 MXN'],
], [1.6, 0.8, 2.6, 1.5], tam=9)
h2('13.2 Operación comercial (estimado)')
par('El plan Hobby de Vercel no permite uso comercial, y con ~7 MB por audio la transferencia gratuita de Supabase '
    'alcanza para unas 700 reproducciones completas al mes. Para vender de verdad:')
costos = [('Vercel Pro', 20), ('Neon Launch (≈50 CU-hora + 1 GB)', 6), ('Supabase Pro (100 GB archivos, 250 GB transferencia)', 25), ('Brevo Free', 0)]
total = sum(c for _, c in costos)
tabla(['Concepto', 'USD/mes', 'MXN/mes'],
      [[n, f'${c}', f'${c * USD_MXN:,.0f}'] for n, c in costos] + [['Total', f'${total}', f'${total * USD_MXN:,.0f}']],
      [3.9, 1.2, 1.4], tam=9)
tabla(['Pago único o anual', 'USD', 'MXN'], [
    ['Cuenta de Google Play (única vez)', '$25', f'${25 * USD_MXN:,.0f}'],
    ['Apple Developer (anual, solo si se publica en iOS)', '$99', f'${99 * USD_MXN:,.0f}'],
    ['Dominio propio (anual, opcional)', '≈$15', f'≈${15 * USD_MXN:,.0f}'],
], [3.9, 1.2, 1.4], tam=9)
h2('13.3 Costo de desarrollo (COCOMO básico, modo orgánico)')
kloc_app, kloc_api, kloc_web = 11.8, 3.7, 10.9
filas, total_mxn = [], 0
SUELDO = 22000  # MXN/mes, desarrollador junior en México (supuesto)
for nombre, k in (('App móvil Flutter', kloc_app), ('API Fastify', kloc_api), ('Web Angular', kloc_web)):
    e = 2.4 * k ** 1.05
    t = 2.5 * e ** 0.38
    filas.append([nombre, f'{k:.1f}', f'{e:.1f}', f'{t:.1f}', f'${e * SUELDO:,.0f}'])
    total_mxn += e * SUELDO
tabla(['Componente', 'KLOC', 'Esfuerzo (pers.-mes)', 'Duración (meses)', f'Costo (MXN, ${SUELDO:,}/mes)'],
      filas + [['Total', f'{kloc_app + kloc_api + kloc_web:.1f}', '', '', f'${total_mxn:,.0f}']],
      [1.7, 0.7, 1.3, 1.2, 1.6], tam=9)
par('E = 2.4·KLOC^1.05 y T = 2.5·E^0.38 (Boehm). Líneas contadas en lib/ (Dart), src/ (API) y src/ (web), sin '
    'pruebas. COCOMO tiende a sobrestimar proyectos pequeños con frameworks modernos: tomarlo como referencia del '
    'valor del sistema, no como lo que costó hacerlo.', tam=9, color=GRIS)

# ═════════════════════════════════════════════════════════════════════════════
h1('14. PWA')
par('**Pendiente (pospuesto).** SkonditBeats Mobile es una app nativa Android; la versión de navegador es la web '
    'Angular, y la PWA del ecosistema es `smart_tv_pwa` (proyecto Skondit). Convertir esta app a PWA requiere '
    'activar Flutter web y reemplazar en web lo que no existe ahí: SQLite (sqflite), almacenamiento seguro, '
    'WorkManager, biometría, notificaciones locales y recorte de imágenes.')

h1('15. Despliegue')
numerada([
    'Base de datos: aplicar las migraciones de `api/db/migraciones/` en Neon antes de desplegar la API '
    '(la del 24/11/2026 ya está aplicada en producción).',
    'API: push a la rama principal de OrlaRC/skonditbeats-backend; Vercel compila y publica.',
    'App: `build_apk.bat` (usa la API de producción por defecto) o `flutter build apk --release`.',
    'Desarrollo contra la PC: `run_cel.bat` (adb reverse tcp:3000 y API_URL=http://127.0.0.1:3000/api).',
])

CARPETA.mkdir(parents=True, exist_ok=True)
doc.save(str(SALIDA))
print('Documento:', SALIDA)
