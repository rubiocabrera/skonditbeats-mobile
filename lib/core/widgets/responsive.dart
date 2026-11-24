import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Puntos de corte de Material 3 (window size classes).
///   compacto  < 600 dp   teléfono en vertical
///   mediano   600–839    teléfono en horizontal, tablet chica, plegable
///   expandido ≥ 840      tablet, Chromebook, ventana grande
class Pantalla {
  Pantalla._();

  static const mediano = 600.0;
  static const expandido = 840.0;

  /// Ancho máximo cómodo para formularios y textos.
  static const anchoLectura = 720.0;

  /// Ancho máximo para listas (catálogo, tickets, usuarios…).
  static const anchoLista = 960.0;

  static double ancho(BuildContext context) => MediaQuery.sizeOf(context).width;
  static bool esCompacta(BuildContext context) => ancho(context) < mediano;
  static bool esExpandida(BuildContext context) => ancho(context) >= expandido;

  /// Columnas para una cuadrícula de tarjetas de [minimo] dp de ancho.
  static int columnas(double anchoDisponible, {double minimo = 320, int maximo = 4}) =>
      (anchoDisponible / minimo).floor().clamp(1, maximo);
}

/// Centra [child] y limita su ancho: en un teléfono en vertical no cambia nada y
/// en una tablet o en horizontal evita renglones de 1 200 px difíciles de leer.
/// Conserva el alto disponible, así que sirve para envolver el `body` completo
/// de un Scaffold (con su Column/Expanded o su ListView).
class AnchoMaximo extends StatelessWidget {
  const AnchoMaximo({super.key, required this.child, this.maximo = Pantalla.anchoLista});

  final Widget child;
  final double maximo;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final ancho = math.min(c.maxWidth, maximo);
      return Align(
        alignment: Alignment.topCenter,
        child: SizedBox(width: ancho, height: c.hasBoundedHeight ? c.maxHeight : null, child: child),
      );
    },
  );
}
