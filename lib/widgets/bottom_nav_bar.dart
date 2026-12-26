import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../providers/store_provider.dart';

/// Empat tab utama KOPEX STORE. Warna diambil dari tema, latar gelap eksplisit
/// supaya konsisten walau dipakai di luar `KopexStoreApp`.
enum AppTab { home, shop, favorites, account }

class BottomNavBar extends StatelessWidget {
  const BottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const List<String> labels = <String>[
    'Home',
    'Shop',
    'Favorit',
    'Akun',
  ];

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      backgroundColor: AppColors.navBar,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      destinations: const <NavigationDestination>[
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront),
          label: 'Shop',
        ),
        NavigationDestination(
          icon: Icon(Icons.favorite_border),
          selectedIcon: Icon(Icons.favorite),
          label: 'Favorit',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Akun',
        ),
      ],
    );
  }
}

/// Tombol tas dengan badge jumlah item dari server.
class CartActionButton extends StatelessWidget {
  const CartActionButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Selector<StoreProvider, int>(
      selector: (_, StoreProvider s) => s.itemCount,
      builder: (BuildContext context, int count, Widget? _) {
        return Semantics(
          button: true,
          label: 'Tas belanja, $count item',
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              IconButton(
                tooltip: 'Tas belanja',
                icon: const Icon(Icons.shopping_bag_outlined),
                onPressed: onPressed,
              ),
              if (count > 0)
                Positioned(
                  right: 4,
                  top: 4,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
