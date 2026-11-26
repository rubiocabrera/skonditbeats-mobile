import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../player/mini_player.dart';
import '../../tv/tv_cast_controller.dart';

/// Estructura del cliente: barra inferior (Inicio, Tienda, Paquetes, Carrito)
/// y el mini-reproductor arriba de ella. Cada pestaña conserva su estado.
/// En pantallas anchas (horizontal, tablet) la barra pasa a un riel lateral
/// para no gastar alto, que es lo que falta en horizontal.
class ClientShell extends ConsumerWidget {
  const ClientShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartCount = ref.watch(cartProvider).length;
    // Mantiene viva la conexión con la Smart TV mientras se usa la tienda: así la TV
    // refleja lo que suena desde el primer beat.
    ref.listen(tvCastProvider, (_, _) {});
    void ir(int i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex);

    if (!Pantalla.esCompacta(context)) {
      final carrito = Badge(
        isLabelVisible: cartCount > 0,
        label: Text('$cartCount'),
        backgroundColor: AppColors.primary,
        textColor: Colors.black,
        child: const Icon(Icons.shopping_cart_outlined),
      );
      return Scaffold(
        body: SafeArea(
          right: false,
          child: Row(
            children: [
              NavigationRail(
                backgroundColor: AppColors.surface,
                indicatorColor: AppColors.primary,
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: ir,
                labelType: NavigationRailLabelType.all,
                extended: false,
                destinations: [
                  const NavigationRailDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home, color: Colors.black),
                    label: Text('Inicio'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.storefront_outlined),
                    selectedIcon: Icon(Icons.storefront, color: Colors.black),
                    label: Text('Tienda'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.library_music_outlined),
                    selectedIcon: Icon(Icons.library_music, color: Colors.black),
                    label: Text('Paquetes'),
                  ),
                  NavigationRailDestination(
                    icon: carrito,
                    selectedIcon: Badge(
                      isLabelVisible: cartCount > 0,
                      label: Text('$cartCount'),
                      child: const Icon(Icons.shopping_cart, color: Colors.black),
                    ),
                    label: const Text('Carrito'),
                  ),
                ],
              ),
              const VerticalDivider(width: 1, color: AppColors.border),
              Expanded(
                child: Column(
                  children: [
                    Expanded(child: navigationShell),
                    const MiniPlayer(),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            backgroundColor: AppColors.surface,
            indicatorColor: AppColors.primary,
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: ir,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: Colors.black),
                label: 'Inicio',
              ),
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront, color: Colors.black),
                label: 'Tienda',
              ),
              const NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music, color: Colors.black),
                label: 'Paquetes',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: cartCount > 0,
                  label: Text('$cartCount'),
                  backgroundColor: AppColors.primary,
                  textColor: Colors.black,
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: cartCount > 0,
                  label: Text('$cartCount'),
                  child: const Icon(Icons.shopping_cart, color: Colors.black),
                ),
                label: 'Carrito',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
