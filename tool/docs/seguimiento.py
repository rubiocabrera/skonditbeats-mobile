"""Documento de seguimiento del proyecto SkonditBeats (Word, mismo formato que las prácticas).

    python tool/docs/seguimiento.py
    powershell -ExecutionPolicy Bypass -File tool/p11/word_pdf.ps1 "<ruta .docx>"   # índice + PDF
"""
import copy
import json
import re
from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor
from PIL import Image, ImageDraw, ImageFont

RAIZ = Path(__file__).resolve().parents[2]
CARPETA = Path(r'D:\Flutter\DOCUMENTO SEGUIMIENTO - SkonditBeats')
CAPS = CARPETA / 'capturas'
CAPS.mkdir(parents=True, exist_ok=True)
PLANTILLA = Path(r'D:\Flutter\PRACTICA 8 - DMI\Practica 8 - Pruebas de caja negra - Orlando Rubio Cabrera.docx')
SALIDA = CARPETA / 'Documento de seguimiento - SkonditBeats - Orlando Rubio Cabrera.docx'

AZUL = RGBColor(0x1F, 0x3A, 0x5F)
ROJO = RGBColor(0xA6, 0x1B, 0x1B)
VERDE = RGBColor(0x2F, 0x7D, 0x4A)
GRIS = RGBColor(0x59, 0x59, 0x59)
ANCHO = 9360

_src = (RAIZ / 'tool/p11/informe.py').read_text(encoding='utf-8')
_bloque = _src.split('# ── Documento a partir de la plantilla')[1].split('# Atajos a los datos medidos')[0]
exec(_bloque.split('\n', 1)[1])

P8 = Path(r'D:\Flutter\PRACTICA 8 - DMI\capturas')
P12 = Path(r'D:\Flutter\PRACTICA 12 - DMI\capturas')
TV = Path(r'D:\Flutter\Skondit\docs\pwa\evidencias')
CEL = Path(r'D:\Flutter\Skondit\docs\pwa\celular')
APP_TESTS = '208/208 pasan'
VERIF = json.loads((TV / 'verificacion_pwa.json').read_text(encoding='utf-8'))


def recorte(src, nombre, alto=None):
    """Copia reducida de una captura (el .docx queda ligero)."""
    im = Image.open(src).convert('RGB')
    if im.width > 1000:
        r = 1000 / im.width
        im = im.resize((1000, round(im.height * r)))
    dst = CAPS / nombre
    im.save(dst, quality=85)
    return dst


def cel(*items, ancho=1.55):
    galeria([(recorte(r, Path(r).stem + '.jpg'), pie) for r, pie in items], ancho=ancho)


def tv(ruta, pie, ancho=6.2):
    imagen(recorte(ruta, Path(ruta).stem + '.jpg'), ancho_max=ancho, pie=pie)


# ── Diagramas (PIL) ────────────────────────────────────────────────────────────
def fuente(t, negrita=False):
    try:
        return ImageFont.truetype('C:/Windows/Fonts/' + ('calibrib.ttf' if negrita else 'calibri.ttf'), t)
    except OSError:
        return ImageFont.load_default()


def caja(d, x, y, w, h, titulo, lineas, color):
    d.rounded_rectangle([x, y, x + w, y + h], 18, fill='#FFFFFF', outline=color, width=4)
    d.rounded_rectangle([x, y, x + w, y + 54], 18, fill=color)
    d.rectangle([x, y + 36, x + w, y + 54], fill=color)
    d.text((x + w / 2, y + 27), titulo, fill='white', font=fuente(26, True), anchor='mm')
    for i, l in enumerate(lineas):
        d.text((x + 16, y + 70 + i * 30), l, fill='#222', font=fuente(21))


def flecha(d, a, b, texto='', color='#1F3A5F', doble=True):
    d.line([a, b], fill=color, width=4)
    import math
    for (p, q) in ([(a, b), (b, a)] if doble else [(a, b)]):
        ang = math.atan2(q[1] - p[1], q[0] - p[0])
        for s in (2.6, -2.6):
            d.line([q, (q[0] - 18 * math.cos(ang + s / 6), q[1] - 18 * math.sin(ang + s / 6))], fill=color, width=4)
    if texto:
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        for i, t in enumerate(texto.split('\n')):
            d.text((mx, my - 14 + i * 24), t, fill='#A61B1B', font=fuente(19, True), anchor='mm')


def diagrama_arquitectura():
    im = Image.new('RGB', (1800, 1000), 'white')
    d = ImageDraw.Draw(im)
    caja(d, 40, 60, 470, 330, 'App móvil (Flutter)', ['Android 10+ · Huawei FRL-L23', 'Riverpod · go_router · Dio', 'Cámara (QR) · biometría', 'Audio en 2.º plano · SQLite', 'Control remoto de la TV'], '#1F3A5F')
    caja(d, 40, 600, 470, 330, 'Smart TV (PWA)', ['HTML/CSS/JS sin framework', 'Manifest + Service Worker', 'Offline: shell, biblioteca, audio', 'D-pad · gamepad · Media Session', 'Wake Lock · diseño adaptable'], '#2F7D4A')
    caja(d, 1290, 60, 470, 300, 'Web (Angular 21)', ['Tienda y panel ERP', 'Vercel (CDN)', 'Mismo backend y misma base'], '#59595A')
    caja(d, 665, 330, 470, 330, 'API REST (Fastify + TS)', ['Vercel Functions (iad1)', 'JWT + sesiones revocables', '/api/tv: emparejar, vincular,', 'control, reporte, biblioteca', 'Bitácora de auditoría'], '#A61B1B')
    caja(d, 1290, 520, 470, 200, 'PostgreSQL (Neon)', ['AWS us-east-1 · PG 18', 'tv_dispositivos · tv_reproduccion'], '#1F3A5F')
    caja(d, 1290, 770, 470, 170, 'Supabase Storage', ['Audio MP3 y portadas (CDN)'], '#59595A')
    flecha(d, (510, 230), (665, 430), 'HTTPS + JWT\n(Bearer)')
    flecha(d, (510, 760), (665, 580), 'HTTPS +\nX-Tv-Token')
    flecha(d, (1290, 230), (1135, 400), 'HTTPS + JWT')
    flecha(d, (1135, 560), (1290, 620), 'SQL')
    flecha(d, (510, 880), (1290, 860), 'audio / portadas (GET)', doble=False)
    flecha(d, (275, 390), (275, 600), 'QR / código de 6 dígitos\n(emparejamiento)', color='#2F7D4A')
    ruta = CAPS / 'diagrama_arquitectura.png'
    im.save(ruta)
    return ruta


def diagrama_secuencia():
    im = Image.new('RGB', (1800, 1150), 'white')
    d = ImageDraw.Draw(im)
    cols = {'TV (PWA)': 250, 'API /api/tv': 900, 'App móvil': 1550}
    for n, x in cols.items():
        d.rounded_rectangle([x - 190, 20, x + 190, 90], 14, fill='#1F3A5F')
        d.text((x, 55), n, fill='white', font=fuente(28, True), anchor='mm')
        d.line([(x, 90), (x, 1120)], fill='#BBBBBB', width=3)
    pasos = [
        ('TV (PWA)', 'API /api/tv', 'POST /emparejar → token (solo la TV) + código 123456'),
        ('TV (PWA)', 'TV (PWA)', 'Muestra QR "SKONDIT-TV:123456" y el código'),
        ('App móvil', 'App móvil', 'Escanea el QR con la cámara (o escribe el código)'),
        ('App móvil', 'API /api/tv', 'POST /vincular {codigo} con JWT del usuario'),
        ('TV (PWA)', 'API /api/tv', 'GET /estado (cada 2 s) → vinculada con "Orlando"'),
        ('TV (PWA)', 'API /api/tv', 'GET /biblioteca → beats comprados de la cuenta'),
        ('App móvil', 'API /api/tv', 'PUT /control {beat, segundo, play, destino: tv} (comando+1)'),
        ('TV (PWA)', 'API /api/tv', 'GET /reproduccion (cada 2 s): comando nuevo → reproduce'),
        ('TV (PWA)', 'API /api/tv', 'POST /reproduccion/reporte (cada 5 s): posición real'),
        ('App móvil', 'API /api/tv', 'GET /control (cada 2 s) → barra de avance del control remoto'),
        ('App móvil', 'API /api/tv', 'DELETE /tv/:id → el token de la TV deja de servir'),
    ]
    y = 140
    for a, b, t in pasos:
        xa, xb = cols[a], cols[b]
        if xa == xb:
            d.rounded_rectangle([xa - 230, y - 22, xa + 230, y + 22], 10, outline='#2F7D4A', width=3, fill='#EEF7F0')
            d.text((xa, y), t, fill='#1F3A5F', font=fuente(19), anchor='mm')
        else:
            flecha(d, (xa, y + 14), (xb, y + 14), doble=False, color='#A61B1B')
            d.text(((xa + xb) / 2, y - 10), t, fill='#222', font=fuente(20), anchor='mm')
        y += 90
    ruta = CAPS / 'diagrama_secuencia.png'
    im.save(ruta)
    return ruta


# ═════════════════════════════════════════════════════════════════════════════
# Portada
for t, tam, neg in (('Universidad Tecnológica de Querétaro', 16, True), ('Desarrollo Móvil Integral · 10.º cuatrimestre', 13, False)):
    par(t, tam=tam, negrita=neg, color=AZUL, alin=WD_ALIGN_PARAGRAPH.CENTER)
doc.add_paragraph()
par('Documento de seguimiento del proyecto', tam=22, negrita=True, color=AZUL, alin=WD_ALIGN_PARAGRAPH.CENTER)
par('SkonditBeats: ecosistema móvil con Smart TV (PWA)', tam=15, color=AZUL, alin=WD_ALIGN_PARAGRAPH.CENTER)
doc.add_paragraph()
imagen(RAIZ / 'assets' / 'images' / 'logo.png', ancho_max=1.6) if (RAIZ / 'assets/images/logo.png').exists() else None
doc.add_paragraph()
for linea in ('Alumno: Orlando Rubio Cabrera', 'Docente: MANUEL CONTRERAS CASTILLO', 'Grupo: IDGS16',
              'Fecha: 25 de noviembre de 2026'):
    par(linea, tam=12, alin=WD_ALIGN_PARAGRAPH.CENTER)
doc.add_paragraph()
par('Repositorios: app móvil rubiocabrera/skonditbeats-mobile · API OrlaRC/skonditbeats-backend · '
    'web OrlaRC/skonditbeats-frontend · Smart TV OrlaRC/ProyectoSkondiBeats', tam=9, color=GRIS, alin=WD_ALIGN_PARAGRAPH.CENTER)
salto()
par('Índice', tam=16, negrita=True, color=AZUL)
campo_toc()
salto()

# ═════════════════════════════════════════════════════════════════════════════
h1('1. Introducción')
par('SkonditBeats es una plataforma para que raperos, cantantes y creadores de contenido descubran, escuchen y compren '
    'instrumentales (beats) de géneros como Rap, Trap y Drill. Nació en cuatrimestres anteriores como dos desarrollos '
    'separados: la tienda web con panel de administración (Desarrollo Web Integral) y un ecosistema de dispositivos '
    'inteligentes con wearable, teléfono y Smart TV (Desarrollo para Dispositivos Inteligentes).')
par('En este cuatrimestre se unificó todo en **SkonditBeats Mobile**, una app Flutter que consume la misma API y la misma '
    'base de datos que la web, y en esta última unidad se integró la **Smart TV como aplicación web progresiva (PWA)** '
    'vinculada a la cuenta del usuario: la TV muestra la biblioteca de beats comprados y el teléfono la controla como un '
    'control remoto. Este documento reúne el planteamiento, el seguimiento de avances con fechas, las decisiones y cambios, '
    'el diseño, el funcionamiento de cada apartado con capturas, la integración con dispositivos, la seguridad, las pruebas '
    'y la relación de cada práctica de laboratorio con el proyecto.')

h1('2. Planteamiento del problema')
par('Al iniciar el cuatrimestre, SkonditBeats operaba como **clientes aislados** que compartían la idea del negocio pero no la '
    'arquitectura:')
vinetas([
    'La web usaba su API con JWT, OTP, roles y bitácora; la app del teléfono tenía un inicio de sesión de demostración con '
    'credenciales fijas y leía Supabase directamente con una llave pública, sin pasar por las reglas de negocio.',
    'La Smart TV del cuatrimestre anterior leía un **único renglón global** (`now_playing`) con una clave compartida: si dos '
    'personas la usaban, se pisaban, y cualquiera con la clave podía ver lo que sonaba.',
    'La TV era un lienzo fijo de 1920×1080 escalado, sin diseño adaptable, y su caché offline no distinguía datos en tiempo real.',
    'La lógica de compra estaba duplicada y los datos no pasaban por las mismas validaciones ni por la auditoría.',
])
par('**Problema:** ¿cómo ofrecer una experiencia de escucha y compra coherente en el celular y en la pantalla grande, con una '
    'sola fuente de verdad, segura por usuario y que funcione aun con conexión inestable?')

h1('3. Justificación')
par('Mantener clientes separados para un mismo negocio duplica el mantenimiento y crea huecos de seguridad. La solución es un '
    'ecosistema con **una sola API y una sola base de datos** (PostgreSQL en Neon), donde:')
vinetas([
    '**El smartphone es el centro (hub):** concentra la cuenta, la compra y la seguridad (JWT, OTP, biometría) y usa el '
    'hardware del celular (cámara, bocina, botones de volumen, vibración, red).',
    '**La Smart TV es una PWA:** se instala desde el navegador de la TV, de una PC o de una tablet sin tienda de apps, '
    'funciona sin conexión con lo guardado y se vincula a la cuenta escaneando un QR con el teléfono.',
    '**Público objetivo:** los artistas descubren música desde el celular, pero la escuchan y la presentan en pantallas '
    'grandes (estudio, sala, eventos).',
])
par('Se eligió Flutter para la app porque ya se dominaba, genera Android e iOS con un código y compila a nativo; y HTML/CSS/JS '
    'estándar para la TV porque los navegadores de Smart TV (Android TV, webOS, Tizen) ejecutan PWAs sin instalar SDKs.')

h1('4. Objetivos')
h2('4.1 Objetivo general')
par('Desarrollar un ecosistema móvil para la venta y escucha de beats, formado por una app Flutter y una Smart TV PWA que '
    'comparten la API y la base de datos de SkonditBeats, con autenticación segura, funcionamiento sin conexión e '
    'integración con las capacidades de los dispositivos.')
h2('4.2 Objetivos específicos')
numerada([
    'Unificar autenticación, compras y roles en la API (JWT, OTP, sesiones revocables, bitácora).',
    'Integrar el hardware del celular: cámara, audio en segundo plano, biometría, vibración y conectividad.',
    'Convertir la Smart TV en una PWA instalable, adaptable y con service worker para trabajar sin conexión.',
    'Vincular la TV con la cuenta mediante QR y controlarla desde el teléfono.',
    'Validar con pruebas de caja negra, caja blanca, estrés, automatización con CI y verificación de la PWA.',
])

h1('5. Dispositivos del proyecto')
tabla(['Dispositivo', 'Rol', 'Requisitos / capacidades usadas'], [
    ['Smartphone Android (Huawei FRL-L23, Android 10)', 'Centro del ecosistema: cuenta, compra, control remoto',
     'Android 10+ (minSdk 29), 4 GB RAM, cámara, lector biométrico, bocina/audífonos, 4G o Wi-Fi'],
    ['Smart TV / PC / tablet con navegador', 'Pantalla grande: biblioteca y reproducción',
     'Chrome, Edge, Android TV, webOS o Tizen con soporte de Service Worker; control remoto (D-pad), teclado o gamepad'],
    ['Navegador de escritorio (web Angular)', 'Tienda y panel de administración', 'Cualquier navegador moderno'],
], [1.9, 1.9, 2.7])
par('Decisión de alcance (25 de noviembre): el wearable del cuatrimestre pasado se dejó fuera de esta entrega por decisión '
    'del equipo; el proyecto se concentra en la pareja **smartphone + Smart TV**.', cursiva=True, color=GRIS)

# ═════════════════════════════════════════════════════════════════════════════
h1('6. Seguimiento de avances durante el cuatrimestre')
par('Fechas tomadas de las portadas de cada práctica y del historial de commits de los repositorios.')
h2('6.1 Primer parcial: arquitectura base, unificación y autenticación')
tabla(['Actividad', 'Descripción', 'Fecha', 'Estado'], [
    ['Proyecto Flutter unificado', 'Arquitectura por capas (core/features), Riverpod, go_router, Dio; tema negro/amarillo Material 3', 'Sep 2026', 'Completado'],
    ['Conexión con la API central', 'Consumo de la API de la web; URL por --dart-define, sin secretos en el código', '30/09/2026', 'Completado'],
    ['Login, registro y OTP', 'Validaciones iguales al backend, términos, verificación en dos pasos, redirección por rol', 'Oct 2026', 'Completado'],
    ['Sesión segura', 'Token cifrado en Keystore; HTTP en claro bloqueado; allowBackup=false', 'Oct 2026', 'Completado'],
    ['Biometría', 'Desbloqueo con huella/rostro/PIN al reabrir la app', 'Oct 2026', 'Completado (antes: pendiente)'],
    ['Retiro del login de demostración', 'Todo pasa por la API; sin consultas directas a Supabase', 'Oct 2026', 'Completado'],
], [1.5, 3.0, 0.9, 1.1])
h2('6.2 Segundo parcial: tienda e integración del hardware')
tabla(['Actividad', 'Descripción', 'Fecha', 'Estado'], [
    ['Tienda y paquetes', 'Catálogo con búsqueda y filtros (género, BPM, precio), paquetes y carrito persistente en SQLite', '23/10/2026', 'Completado'],
    ['Reproductor', 'Audio en segundo plano, foco de audio, botones de volumen, pausa al desconectar audífonos, controles en pantalla de bloqueo', '23/10/2026', 'Completado'],
    ['Cámara y galería', 'Foto de perfil y portadas con recorte, compresión y subida por URL firmada (TUS reanudable)', '28/10/2026', 'Completado'],
    ['Pago y biometría', 'Pago simulado, vibración háptica y bloqueo de capturas (FLAG_SECURE) en pago y OTP', '29/10/2026', 'Completado'],
    ['Wearable', 'Conexión BLE con el reloj', '—', 'Descartado (25/11)'],
], [1.5, 3.0, 0.9, 1.1])
h2('6.3 Tercer parcial: administración, calidad y Smart TV PWA')
tabla(['Actividad', 'Descripción', 'Fecha', 'Estado'], [
    ['Módulo de administrador', 'Dashboard, CRUD de beats y paquetes, usuarios y roles, mensajes (mesa de ayuda), auditoría', '11/11/2026', 'Completado'],
    ['Caja blanca y correcciones', 'Cobertura por método, grafos de flujo, DEF-01..DEF-10 corregidos', '11/11/2026', 'Completado'],
    ['Optimización y resiliencia', 'Estrés, CPU/RAM en el Huawei, reintentos con backoff, sin carga infinita sin red', '12/11/2026', 'Completado'],
    ['Automatización y CI', 'Suite AUT-01..06 y GitHub Actions (7 corridas)', '18/11/2026', 'Completado'],
    ['Migración a Neon', 'Base de Supabase a Neon (PostgreSQL 18) con SQL parametrizado', '18/11/2026', 'Completado'],
    ['Sesiones y diseño adaptable', 'Sesiones abiertas revocables, gestor de paquetes, baja de cuentas, teléfono E.164, responsive', '24/11/2026', 'Completado'],
    ['Smart TV PWA vinculada', 'Emparejamiento por QR, control remoto desde la app, manifest, service worker, offline, responsive', '25/11/2026', 'Completado'],
    ['Notificaciones', 'Avisos locales con tareas en segundo plano (workmanager)', 'Nov 2026', 'Completado (sin FCM)'],
], [1.5, 3.0, 0.9, 1.1])

h2('6.4 Cronología de entregas')
tabla(['Fecha', 'Entrega'], [
    ['Septiembre 2026', 'Prácticas 1 y 2 (IoT con sensor infrarrojo, firmware por script)'],
    ['30/09/2026', 'Prácticas 3 (URL preasignada) y 4 (almacenamiento estructurado)'],
    ['14/10/2026', 'Prácticas 5 (código seguro) y 6 (interacción entre dispositivos)'],
    ['Octubre 2026', 'Práctica 7 (asignación de roles masivos)'],
    ['23/10/2026', 'Práctica 8 (pruebas de caja negra)'],
    ['28–29/10/2026', 'Práctica 9 (base de datos compartida) y 10 (seguridad y control de acceso)'],
    ['04/11/2026', 'Examen del segundo parcial'],
    ['11/11/2026', 'Práctica 11 (caja blanca)'],
    ['12/11/2026', 'Práctica 12 (optimización, estrés y resiliencia)'],
    ['18/11/2026', 'Prácticas 13 y 14 (automatización de pruebas y CI)'],
    ['24/11/2026', 'Documentación técnica (arquitectura, red, costos, regiones)'],
    ['25/11/2026', 'Unidad PWA: Smart TV vinculada e integración con la app (este documento)'],
], [1.4, 5.1])

# ═════════════════════════════════════════════════════════════════════════════
h1('7. Evidencia de decisiones y cambios')
tabla(['Fecha', 'Decisión / cambio', 'Motivo', 'Impacto'], [
    ['Sep 2026', 'Unificar web y dispositivos en una app Flutter que consume la API', 'Evitar dos autenticaciones y lógica duplicada', 'Una sola fuente de verdad'],
    ['Oct 2026', 'Quitar el login de demostración y el acceso directo a Supabase', 'Credenciales fijas y llave pública expuesta', 'Todo pasa por JWT, roles y bitácora'],
    ['Oct 2026', 'Notificaciones locales + workmanager en lugar de Firebase Cloud Messaging', 'Sin servidor de push ni cuenta de Firebase', 'Avisos sin dependencia externa'],
    ['11/11/2026', 'Corregir todo lo reportado en caja blanca ("solución aplicada")', 'Defectos reales en códigos HTTP, compras dobles, mensajes', 'DEF-01..DEF-10 cerrados'],
    ['18/11/2026', 'Migrar la base de Supabase a Neon y usar SQL directo', 'La API en Vercel daba 500 y había límites de Supabase', 'Base serverless en la misma región que la API'],
    ['18/11/2026', 'CI en la cuenta rubiocabrera', 'Actions bloqueado en OrlaRC por facturación', 'CI funcionando (7 corridas)'],
    ['24/11/2026', 'Sesiones revocables con jti y baja definitiva de cuentas', 'Cerrar sesión en un celular perdido', 'Seguridad multi-dispositivo'],
    ['25/11/2026', 'La PWA del proyecto es la Smart TV (no la web Angular)', 'La TV ya compartía la base y encaja con "dispositivos inteligentes"', 'Sección C y D sobre la TV'],
    ['25/11/2026', 'Reemplazar el renglón global now_playing por emparejamiento TV ↔ cuenta', 'Usuarios se pisaban; clave compartida', 'Tablas tv_dispositivos y tv_reproduccion; token propio por TV'],
    ['25/11/2026', 'TV adaptable con CSS (clamp, grid auto-fill, media queries) en vez de lienzo fijo escalado', 'Debía funcionar en TV, PC, tablet y celular', '5 tamaños verificados sin desborde'],
    ['25/11/2026', 'Dejar fuera el wearable', 'Decisión del equipo: concentrarse en Smart TV', 'Menos alcance, más calidad en la TV'],
    ['25/11/2026', 'La cámara del lector QR se enciende solo al tocar "Escanear"', 'En el Huawei la vista quedaba en negro y es mejor para privacidad', 'Pantalla estable y permiso pedido en contexto'],
], [0.85, 2.0, 1.85, 1.8], tam=8.5)

# ═════════════════════════════════════════════════════════════════════════════
h1('8. Diseño y arquitectura de la solución')
h2('8.1 Arquitectura del sistema')
par('Arquitectura cliente-servidor de tres capas. Los tres clientes (app, TV y web) comparten una API REST sin estado y una '
    'base PostgreSQL; los archivos multimedia se sirven desde Supabase Storage por CDN.')
imagen(diagrama_arquitectura(), ancho_max=6.4, pie='Figura 1. Arquitectura del ecosistema SkonditBeats.')
tabla(['Capa', 'Componente', 'Tecnología'], [
    ['Presentación', 'App móvil', 'Flutter 3 / Dart 3.12, Material 3, Riverpod 3, go_router, Dio'],
    ['Presentación', 'Smart TV (PWA)', 'HTML5, CSS (grid, clamp, media queries), JavaScript, Service Worker, Web App Manifest'],
    ['Presentación', 'Web', 'Angular 21, PrimeNG, Vercel'],
    ['Lógica', 'API REST', 'Node.js, Fastify 5, TypeScript, JWT, Vercel Functions'],
    ['Datos', 'Base de datos', 'PostgreSQL 18 en Neon (AWS us-east-1)'],
    ['Datos', 'Archivos', 'Supabase Storage + CDN'],
], [1.1, 1.4, 4.0])
h2('8.2 Arquitectura de la app y de la PWA')
tabla(['Proyecto', 'Organización'], [
    ['App (lib/)', 'core/ (red, rutas, tema, seguridad, almacenamiento) y features/ por funcionalidad, cada una con domain, data y presentation. Nuevo módulo features/tv: TvRepository (API), TvCastController (estado y sondeo) y pantallas TvScreen/VincularTvScreen/ControlTv.'],
    ['Smart TV (smart_tv_pwa/)', 'index.html + css/tv.css; js/logic.js (QR y cálculo de posición, probado con Node), api.js (cliente /api/tv), app.js (biblioteca, reproductor, D-pad), sync.js (órdenes del teléfono), pairing.js (emparejamiento), devices.js (Media Session, Wake Lock, gamepad, permisos), pwa.js (SW, instalación, offline); sw.js y manifest.webmanifest.'],
    ['API (src/routes/tv)', 'Rutas públicas para la TV (con su token) y rutas del usuario (con JWT). Migración db/migraciones/2026-11-25_smart_tv.sql.'],
], [1.5, 5.0])
h2('8.3 Modelo de datos de la Smart TV')
tabla(['Tabla', 'Campos clave', 'Para qué'], [
    ['tv_dispositivos', 'id, token_hash (SHA-256), nombre, codigo (6 dígitos), codigo_expira_at, user_id, vinculado_at, ultimo_contacto, revocado_at', 'Una fila por TV; el token nunca se guarda en claro'],
    ['tv_reproduccion', 'user_id (PK), beat_id, position_sec, duration_sec, playing, destino (app|tv), volumen, comando, tv_position_sec, tv_playing, tv_reportado_at', 'Lo que suena para cada cuenta: órdenes del teléfono y reporte de la TV'],
], [1.3, 3.4, 1.8])
h2('8.4 Flujo de emparejamiento y control')
imagen(diagrama_secuencia(), ancho_max=6.4, pie='Figura 2. Secuencia de emparejamiento y control remoto.')

# ═════════════════════════════════════════════════════════════════════════════
h1('9. Diseño de interfaz y experiencia de usuario')
tabla(['Aspecto', 'Decisión'], [
    ['Identidad', 'Fondo negro (#0B0B0B), amarillo de marca (#FACC15) para acciones, verde (#2AC227) para estados correctos, logo SkonditBeats.'],
    ['App', 'Material 3, barra inferior con Inicio, Tienda, Paquetes y Carrito; mini reproductor persistente; puntos de corte compacto <600, mediano 600–839, expandido ≥840 dp.'],
    ['TV (10 pies)', 'Tipografía que crece con la pantalla (clamp), foco amarillo visible, navegación con flechas/OK/Atrás del control remoto, atajos de teclado y gamepad.'],
    ['TV adaptable', '≥1280 px menú lateral; 768–1279 menú solo con íconos; <768 menú inferior, 1–2 columnas y reproductor vertical; respeta prefers-reduced-motion.'],
    ['Retroalimentación', 'Avisos (toast) al vincular o recibir órdenes; estado "Controlado desde el teléfono"/"Sonando en el teléfono"; banner sin conexión y de nueva versión.'],
    ['Accesibilidad', 'Contraste alto, botones de 48 dp o más, etiquetas aria, sin depender solo del color (texto de estado).'],
], [1.3, 5.2])
cel((CEL / '01_inicio.png', 'Inicio de la app'), (P8 / 'RF01_catalogo.png', 'Tienda (catálogo)'), (P8 / 'RF_paquetes.png', 'Paquetes'), (CEL / '02_perfil.png', 'Perfil con acceso a Smart TV'))
tv(TV / '05_responsivo_pc_1366x768.png', 'Figura 3. Smart TV en una PC de 1366×768 (menú con íconos).', ancho=5.2)

# ═════════════════════════════════════════════════════════════════════════════
h1('10. Funcionamiento de la aplicación por apartados')
h2('10.1 Autenticación y seguridad de acceso')
par('Inicio de sesión con correo y contraseña o con Google, verificación en dos pasos con código OTP por correo, bloqueo de 15 '
    'minutos tras 5 intentos, desbloqueo biométrico al reabrir la app y sesiones abiertas que se pueden cerrar a distancia.')
cel((P8 / 'RF06_login_cliente_ok.png', 'Inicio de sesión'), (P8 / 'RV01b_login_correo_invalido.png', 'Validación de campos'),
    (CEL / '09_bloqueo_biometrico.png', 'Desbloqueo biométrico'), (P8 / 'RP03_historial_accesos.png', 'Historial de accesos'))
h2('10.2 Tienda, paquetes, carrito y pago')
par('Catálogo con búsqueda y filtros por género, BPM y precio; vista previa del audio; paquetes con descuento; carrito '
    'persistente en SQLite que quita lo ya comprado en otro dispositivo; pago simulado con confirmación biométrica.')
cel((P8 / 'RF02_filtro_rap.png', 'Filtro por género'), (P8 / 'RF03_agregar_carrito.png', 'Agregar al carrito'),
    (P8 / 'RP01b_paquete_quita_suelto.png', 'Paquete quita beats sueltos'), (P8 / 'RF07_pago_exitoso.png', 'Pago exitoso'))
h2('10.3 Reproductor, perfil y sin conexión')
par('El reproductor sigue en segundo plano con controles en la pantalla de bloqueo; el perfil permite cambiar la foto con la '
    'cámara (recorte y compresión) y ver subidas/descargas reanudables. Sin red, la app lo indica y conserva el carrito.')
cel((P8 / 'RF05_perfil.png', 'Perfil'), (P8 / 'E02_tienda_sin_conexion.png', 'Tienda sin conexión'),
    (P8 / 'RP04_beat_comprado.png', 'Beat ya comprado'), (CEL / '03_smart_tv_lista.png', 'TVs vinculadas'))
h2('10.4 Administración')
par('El administrador tiene panel con estadísticas, gestor de beats y paquetes con subida de audio e imágenes, usuarios y '
    'roles (individual y masivo), mesa de ayuda con tickets y auditoría.')
cel((P8 / 'RN02_admin_panel.png', 'Panel de administración'), (P12 / 'despues-01-gestor-beats.png', 'Gestor de beats'),
    (P12 / 'despues-03-mesa-ayuda.png', 'Mesa de ayuda'), (P12 / 'despues-05-panel.png', 'Estadísticas'))
h2('10.5 Smart TV desde la app')
par('Desde Perfil → Smart TV se vinculan pantallas: la cámara se enciende al tocar "Escanear el código QR" (el permiso se pide '
    'en ese momento) y siempre se puede escribir el código de 6 dígitos. La lista muestra si cada TV está encendida y permite '
    'desvincularla. Capturas tomadas en el Huawei FRL-L23 durante la prueba real del 25/11/2026.')
cel((CEL / '05_vincular_tv.png', 'Vincular TV'), (CEL / '04_permiso_camara.png', 'Permiso de cámara en tiempo de ejecución'),
    (CEL / '06_escaner_qr.png', 'Lector QR activo'), (CEL / '08_tv_vinculada_lista.png', 'TV vinculada y encendida'))

# ═════════════════════════════════════════════════════════════════════════════
h1('11. Desarrollo de la aplicación tipo PWA (Smart TV)')
h2('11.1 Funcionamiento')
par('Al abrirse por primera vez, la TV pide un emparejamiento y muestra un QR y un código; al vincularla desde la app muestra la '
    'biblioteca de esa cuenta. Se navega con el control remoto (flechas, OK, Atrás), teclado, ratón, pantalla táctil o gamepad. '
    'El teléfono puede mandarle un beat ("Reproducir en la TV") o solo reflejar lo que suena en el celular.')
tv(TV / '01_emparejar_tv.png', 'Figura 4. TV sin vincular: QR generado en el propio navegador y código de 6 dígitos.')
tv(CEL / 'T1_tv_tras_vincular.png', 'Figura 5. La TV tras vincularla desde el Huawei: biblioteca de la cuenta de Orlando Rubio.')
tv(TV / '03_controlada_desde_telefono.png', 'Figura 6. Beat enviado desde el teléfono: la TV reproduce desde el segundo indicado.')
tv(TV / '04_espejo_telefono.png', 'Figura 7. Modo espejo: suena en el teléfono y la TV muestra el avance sin duplicar el audio.')
h2('11.2 Manifiesto y configuración PWA')
tabla(['Campo', 'Valor', 'Para qué'], [
    ['name / short_name', 'SkonditBeats TV / SkonditTV', 'Nombre al instalar y bajo el ícono'],
    ['id, start_url, scope', './?app=skondit-tv, ./?origen=pwa, ./', 'Identidad estable de la app y alcance'],
    ['display / display_override', 'fullscreen → standalone → minimal-ui', 'Pantalla completa en TV; respaldo en otros equipos'],
    ['orientation', 'any', 'TV horizontal, celular vertical u horizontal'],
    ['theme_color / background_color', '#0B0B0B', 'Barra y pantalla de arranque con la marca'],
    ['icons', '96, 192, 512 (any) y 192, 512 (maskable)', 'Íconos normales y adaptativos con zona segura'],
    ['screenshots', '1920×1080 (wide) y 390×844 (narrow)', 'Diálogo de instalación enriquecido'],
    ['shortcuts', 'Biblioteca, Reproductor, Dispositivo', 'Accesos directos al mantener presionado el ícono'],
    ['categories / lang', 'music, entertainment / es-MX', 'Clasificación e idioma'],
], [1.7, 2.4, 2.4])
par('Además, index.html declara `theme-color`, `apple-touch-icon` y metadatos `apple-mobile-web-app-*` para iOS, y una '
    'Content-Security-Policy que solo permite scripts propios y conexiones a la API y a Supabase.')
h2('11.3 Service Worker y funcionamiento offline')
tabla(['Recurso', 'Estrategia', 'Motivo'], [
    ['App shell (HTML, CSS, JS, íconos)', 'Precarga al instalar + stale-while-revalidate', 'Abre al instante y sin red'],
    ['Navegación', 'Red primero (3 s) y, sin red, index guardado', 'Siempre abre algo'],
    ['/api/tv/biblioteca', 'Red primero (4 s); sin red, última copia marcada X-Desde-Cache', 'Biblioteca disponible sin conexión'],
    ['/api/tv/estado, reproducción, reporte', 'Solo red', 'Tiempo real: no mostrar órdenes viejas'],
    ['Portadas (Supabase)', 'Caché primero, máx. 80', 'Menos datos y carga rápida'],
    ['Audio', 'Caché con respuestas parciales 206 (Range); descarga explícita y automática (máx. 15)', 'Escuchar sin conexión lo guardado'],
    ['Videos de fondo', 'Solo red', 'Decorativos y pesados (22 MB)'],
], [1.9, 2.6, 2.0])
par('Las actualizaciones no se aplican a media canción: el SW nuevo espera y la página muestra "Hay una versión nueva" con el '
    'botón **Actualizar ahora** (mensaje ACTIVAR → skipWaiting → recarga). La TV revisa actualizaciones cada hora.')
tv(TV / '08_sin_conexion.png', 'Figura 8. Sin red: banner, biblioteca desde la caché y beat guardado reproduciéndose.')
h2('11.4 Diseño responsivo e instalabilidad')
tv(TV / '07_panel_dispositivo.png', 'Figura 9. Panel Dispositivo: instalación, SW, almacenamiento persistente, capacidades y descarga offline.')
galeria([(recorte(TV / '05_responsivo_movil_390x844.png', 'r_movil.jpg'), 'Celular 390×844'),
         (recorte(TV / '06_reproductor_movil.png', 'r_movil_rep.jpg'), 'Reproductor en celular'),
         (recorte(TV / '05_responsivo_tablet_1024x768.png', 'r_tablet.jpg'), 'Tablet 1024×768')], ancho=2.0)
par('Chrome confirma que es instalable (`Page.getInstallabilityErrors` sin errores) y la app ofrece su propio botón '
    '**Instalar** (evento beforeinstallprompt); al instalarse abre en pantalla completa.')

# ═════════════════════════════════════════════════════════════════════════════
h1('12. Integración con dispositivos inteligentes')
h2('12.1 Comunicación con el dispositivo inteligente')
par('El smartphone y la Smart TV se comunican a través de la API con HTTPS, cada uno con su credencial: el teléfono con el JWT '
    'de la sesión y la TV con un token propio que obtiene al emparejarse. La vinculación usa un canal visual (QR con '
    '`SKONDIT-TV:código`) y la sincronización usa sondeo corto (2 s) porque Vercel Functions no mantiene WebSockets.')
h2('12.2 Uso de capacidades o sensores')
tabla(['Dispositivo', 'Capacidad', 'Uso'], [
    ['Smartphone', 'Cámara', 'Leer el QR de la TV (mobile_scanner) y foto de perfil'],
    ['Smartphone', 'Lector biométrico', 'Desbloquear la app y confirmar el pago'],
    ['Smartphone', 'Audio, foco y botones de volumen', 'Reproducción en segundo plano, pausa con llamadas o al quitar audífonos'],
    ['Smartphone', 'Motor de vibración', 'Confirmación háptica al vincular, enviar a la TV o en errores'],
    ['Smartphone', 'Conectividad', 'Detectar sin red y reintentar'],
    ['Smart TV', 'Control remoto (D-pad) y gamepad', 'Navegación con keycodes de Android TV/webOS/Tizen y Gamepad API'],
    ['Smart TV', 'Media Session', 'Teclas multimedia, controles Bluetooth y panel del sistema'],
    ['Smart TV', 'Screen Wake Lock', 'La pantalla no se apaga mientras suena'],
    ['Smart TV', 'Fullscreen, Storage, Network', 'Modo TV, almacenamiento persistente, estado de la red'],
], [1.2, 2.0, 3.3])
h2('12.3 Intercambio y procesamiento de información')
vinetas([
    '**Órdenes con número de comando:** cada PUT del teléfono incrementa `comando`; la TV solo actúa cuando cambia, así un '
    'control local en la TV no se pisa con una orden vieja y una orden de hace más de 2 minutos no se ejecuta al abrir.',
    '**Posición interpolada:** entre lecturas, la TV y el teléfono calculan la posición con `posición + (ahora − actualizado)` '
    'sin pasar de la duración; la TV reporta su posición real cada 5 s y el teléfono la usa si es reciente (<15 s).',
    '**Destino app/tv:** con "tv" la TV reproduce y aplica volumen y segundo; con "app" solo muestra el avance (espejo).',
    '**Biblioteca por cuenta:** la TV recibe solo los beats de órdenes COMPLETADAS de la cuenta vinculada.',
])
h2('12.4 Manejo de permisos y compatibilidad')
tabla(['Situación', 'Manejo'], [
    ['Permiso de cámara negado o sin cámara', 'Se pide solo al tocar "Escanear"; si se niega, mensaje y código de 6 dígitos a mano'],
    ['Autoplay bloqueado en la TV', 'Aviso "Pulsa OK para activar el sonido" y reproduce al confirmar'],
    ['Navegador sin una API', 'Detección antes de usar (mediaSession, wakeLock, getGamepads, fullscreenEnabled, storage.persist); la TV sigue funcionando'],
    ['Almacenamiento', 'Se pide persistencia y se revisa la cuota (30 MB libres) antes de descargar audio'],
    ['Red', 'Banner sin conexión, punto de estado rojo/verde, reintento automático al volver'],
    ['Plataformas probadas', 'Chrome 158 (Windows) en 1920×1080, 1366×768, 1024×768, 390×844 y 844×390; app en Android 10 (Huawei)'],
], [2.0, 4.5])

# ═════════════════════════════════════════════════════════════════════════════
h1('13. Seguridad y calidad del software')
h2('13.1 Protección de información y autenticación')
vinetas([
    'JWT con sesiones revocables (jti), contraseñas con bcrypt, OTP por correo, bloqueo tras 5 intentos y rol leído de la base en cada petición.',
    'Token de la app cifrado en Keystore (flutter_secure_storage) y FLAG_SECURE en pago y OTP.',
    '**TV:** token aleatorio de 256 bits; en la base solo su SHA-256; su alcance se limita a biblioteca y reproducción de una cuenta; se revoca desde la app o desde la TV.',
    'Código de vinculación de 6 dígitos válido 10 minutos, de un solo uso, y freno a fuerza bruta: 5 códigos incorrectos en 10 min → 429.',
    'Bitácora: TV_VINCULADA, TV_DESVINCULADA, TV_CODIGO_INVALIDO. CSP en la PWA y CORS sin credenciales para /api/tv.',
])
h2('13.2 Pruebas y validación')
pasan = sum(p['resultado'] == 'PASA' for p in VERIF['pruebas'])
tabla(['Suite', 'Resultado'], [
    ['API (node:test contra PostgreSQL real), incluye 10 nuevas de /api/tv', '127/127 pasan'],
    ['App Flutter (unitarias, widgets, caja blanca, automatización)', f'{APP_TESTS}'],
    ['Lógica de la TV (QR con vector del estándar "HELLO WORLD" 1-M, posición)', '4/4 pasan'],
    ['Verificación automática de la PWA en Chrome (tool/pwa/verificar.mjs)', f'{pasan}/{len(VERIF["pruebas"])} pasan'],
    ['Prueba manual en el Huawei FRL-L23: vincular por código, lista de TVs, permiso de cámara', 'Correcta (sección 10.5)'],
], [4.6, 1.9])
tabla(['ID', 'Prueba', 'Resultado'], [[p['id'], p['nombre'], p['resultado']] for p in VERIF['pruebas']], [1.3, 4.3, 0.9], tam=8.5)
par('Defectos encontrados durante esta unidad y su solución aplicada:', negrita=True)
tabla(['Defecto', 'Solución aplicada'], [
    ['Pantalla "Vincular TV" en blanco en el Huawei', 'El botón del tema tenía ancho infinito dentro de un Row; se acotó y la cámara se enciende bajo demanda'],
    ['Dependencia circular de Riverpod al tocar play', 'El controlador de TV registra un interceptor en el reproductor (el reproductor ya no depende de la TV)'],
    ['El puerto 8080 lo ocupaba un contenedor Docker', 'La TV se sirve en 5500 (127.0.0.1) para pruebas'],
], [2.4, 4.1])
h2('13.3 Rendimiento, estabilidad y recuperación')
vinetas([
    'Práctica 12: estrés de la API, CPU/RAM y fotogramas en el Huawei; reintentos con backoff exponencial y jitter; sin carga infinita sin red.',
    'TV: shell precargado (17 archivos), imágenes con lazy loading, video de fondo desactivado sin red, con ahorro de datos o con movimiento reducido.',
    'Recuperación: token revocado → la TV vuelve sola al emparejamiento; servidor caído con cuenta vinculada → arranca con lo guardado; actualización del SW controlada por el usuario.',
    'Reproducción local del audio guardado con respuestas 206, de modo que el reproductor puede adelantar sin red.',
])

# ═════════════════════════════════════════════════════════════════════════════
h1('14. Prácticas de laboratorio aplicadas al proyecto')
tabla(['Práctica', 'Dónde y cómo se aplicó en SkonditBeats'], [
    ['1 · IoT con sensor infrarrojo', 'La app reacciona a eventos del dispositivo: pausa al entrar una llamada o desconectar audífonos; la TV reacciona a órdenes del teléfono.'],
    ['2 · Firmware mediante script', 'Uso del hardware por su firmware: biometría, vibración, bocina; en la TV, control remoto y teclas multimedia.'],
    ['3 · Consumo de URL preasignada', 'Subida de fotos/portadas con URL firmada; la TV y la app consumen JSON de la API con manejo de errores 401/404/409/429.'],
    ['4 · Almacenamiento estructurado', 'SQLite (entidad, DAO, migración) en la app; Cache Storage por tipo de recurso en la PWA.'],
    ['5 · Código seguro', 'Validación de entradas, token cifrado, sin datos sensibles en logs; en la TV, token hasheado, CSP y escape de HTML.'],
    ['6 · Interacción entre dispositivos', 'Emparejamiento por QR y control remoto teléfono → TV con sincronización de posición.'],
    ['7 · Asignación de roles masivos', 'Cambio de rol individual y masivo desde la app; las rutas /admin validan el rol.'],
    ['8 · Pruebas de caja negra', 'Casos sobre login, catálogo, carrito, pago; en esta unidad, pruebas funcionales de la TV (TV-01..06).'],
    ['9 · Base de datos compartida', 'App, web y TV leen la misma base (Neon) a través de la API; la TV ve las compras de la cuenta.'],
    ['10 · Seguridad y control de acceso', 'Rol vigente en cada petición; la TV solo accede a su cuenta; una TV ajena no se puede desvincular (404).'],
    ['11 · Caja blanca', 'Cobertura por método, grafos y DEF-01..10 corregidos; pruebas de ramas de /api/tv (código vencido, 429, revocado).'],
    ['12 · Optimización, estrés y resiliencia', 'Mediciones en el Huawei y reintentos; caché offline y reconexión en la TV.'],
    ['13 y 14 · Automatización y CI', 'Suite AUT-01..06 en GitHub Actions; script automático de verificación de la PWA con Chrome.'],
    ['Unidad PWA (esta entrega)', 'Smart TV como PWA instalable, offline, adaptable e integrada con la app móvil.'],
], [1.9, 4.6])

h1('15. Conclusiones')
par('El proyecto pasó de clientes aislados a un ecosistema con una sola API y una sola base. La app móvil concentra la cuenta '
    'y el hardware del teléfono; la Smart TV, ahora PWA, se instala sin tienda, trabaja sin conexión con lo guardado y se '
    'adapta a cualquier pantalla. El emparejamiento por QR resolvió el problema de seguridad del renglón global: cada TV tiene '
    'su token, cada cuenta su reproducción, y el usuario puede revocar el acceso en cualquier momento.')
par('Las pruebas automáticas (API, app, lógica de la TV y verificación en Chrome) y la prueba en el Huawei encontraron defectos '
    'reales que se corrigieron antes de la entrega. Como trabajo futuro quedan el despliegue de la migración y la API nueva en '
    'producción, notificaciones push con FCM y el soporte de AirPlay/Chromecast nativo.')

h1('16. Pendientes para producción')
numerada([
    'Aplicar en Neon las migraciones 2026-11-24_sesiones_y_bajas.sql (ya aplicada) y 2026-11-25_smart_tv.sql.',
    'Hacer merge y desplegar en Vercel la API (ramas feat/sesiones-bajas-paquetes y feat/smart-tv).',
    'Publicar smart_tv_pwa en un hosting HTTPS (p. ej. Vercel) con config.js apuntando a la API de producción.',
    'Generar el APK de la app con la API de producción (build_apk.bat).',
])

h1('Anexo A · Cómo ejecutar la demostración')
codigo([
    '# API local con la base de pruebas',
    'cd D:\\Angular\\erp_beats\\api && node --env-file=local/local.env node_modules/tsx/dist/cli.cjs src/server.ts',
    '# Smart TV',
    'cd D:\\Flutter\\Skondit\\smart_tv_pwa && python -m http.server 5500 --bind 127.0.0.1   ->  http://localhost:5500',
    '# App en el celular (USB)',
    'adb reverse tcp:3000 tcp:3000 && flutter run --dart-define=API_URL=http://127.0.0.1:3000/api',
    '# Pruebas',
    'npm test (API) · flutter test (app) · node --test smart_tv_pwa/test (TV)',
    'node --experimental-websocket tool/pwa/verificar.mjs docs/pwa/evidencias   (PWA en Chrome)',
])

doc.save(SALIDA)
print('OK', SALIDA)
