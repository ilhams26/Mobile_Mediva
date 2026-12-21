import 'package:material_ui/material_ui.dart';

import '../services/cart_service.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'order_screen.dart';
import 'profile_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  int? _cartTargetObatId;
  int? _cartTargetResepId;
  int _cartSyncTrigger = 0;

  @override
  void initState() {
    super.initState();
    CartService.getCart();
  }

  void _openCart({int? targetObatId, int? targetResepId}) {
    setState(() {
      _selectedIndex = 1;
      _cartTargetObatId = targetObatId;
      _cartTargetResepId = targetResepId;
      _cartSyncTrigger++;
    });
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      if (index == 1) {
        _cartTargetObatId = null;
        _cartTargetResepId = null;
        _cartSyncTrigger++;
      }
    });
  }

  Widget _buildCartNavIcon(
    int count,
    ColorScheme colorScheme, {
    required bool active,
  }) {
    final IconData iconData =
        active ? Icons.shopping_cart : Icons.shopping_cart_outlined;

    if (count <= 0) {
      return Icon(iconData);
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(iconData),
        Positioned(
          right: -8,
          top: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
            decoration: BoxDecoration(
              color: colorScheme.error,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count > 99 ? '99+' : count.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentPage() {
    switch (_selectedIndex) {
      case 0:
        return KeyedSubtree(
          key: const ValueKey<int>(0),
          child: HomeScreen(onOpenCart: _openCart),
        );
      case 1:
        return KeyedSubtree(
          key: const ValueKey<int>(1),
          child: CartScreen(
            showBackButton: false,
            targetObatId: _cartTargetObatId,
            targetResepId: _cartTargetResepId,
            syncTrigger: _cartSyncTrigger,
            onExploreMedicines: () => _onItemTapped(0),
          ),
        );
      case 2:
        return KeyedSubtree(
          key: const ValueKey<int>(2),
          child: OrderScreen(onExploreMedicines: () => _onItemTapped(0)),
        );
      case 3:
        return KeyedSubtree(
          key: const ValueKey<int>(3),
          child: ProfileScreen(onOpenOrders: () => _onItemTapped(2)),
        );
      default:
        return KeyedSubtree(
          key: const ValueKey<int>(0),
          child: HomeScreen(onOpenCart: _openCart),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: reducedMotion
          ? _buildCurrentPage()
          : AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.02),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: _buildCurrentPage(),
            ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: CartService.cartCountNotifier,
        builder: (context, cartCount, _) {
          return BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: _onItemTapped,
            selectedItemColor: colorScheme.primary,
            unselectedItemColor: Colors.grey,
            backgroundColor: colorScheme.surface,
            type: BottomNavigationBarType.fixed,
            elevation: 10,
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Beranda',
              ),
              BottomNavigationBarItem(
                icon: _buildCartNavIcon(cartCount, colorScheme, active: false),
                activeIcon:
                    _buildCartNavIcon(cartCount, colorScheme, active: true),
                label: 'Keranjang',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.receipt_long_outlined),
                activeIcon: Icon(Icons.receipt_long),
                label: 'Pesanan',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.person_outline),
                activeIcon: Icon(Icons.person),
                label: 'Profil',
              ),
            ],
          );
        },
      ),
    );
  }
}
