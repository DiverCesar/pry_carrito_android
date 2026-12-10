import 'package:flutter/material.dart';

import '../domain/entities/product.dart';
import '../presentation/views/cart/cart_view.dart';
import '../presentation/views/orders/orders_view.dart';
import '../presentation/views/product_detail/product_detail_view.dart';
import '../presentation/views/settings/settings_view.dart';
import '../presentation/views/shell/main_shell_view.dart';
import '../presentation/views/splash/splash_view.dart';
import '../presentation/views/store/store_view.dart';

class AppRoutes {
  AppRoutes._();

  static Route<T> fadeTo<T>(Widget page, {RouteSettings? settings}) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case SplashView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SplashView(),
        );
      case MainShellView.routeName:
        return fadeTo<void>(const MainShellView(), settings: settings);
      case StoreView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const StoreView(),
        );
      case OrdersView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const OrdersView(),
        );
      case SettingsView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SettingsView(),
        );
      case ProductDetailView.routeName:
        final product = settings.arguments;
        if (product is! Product) {
          throw ArgumentError(
            'La ruta ${ProductDetailView.routeName} requiere un Product en arguments.',
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => ProductDetailView(product: product),
        );
      case CartView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const CartView(),
        );
      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SplashView(),
        );
    }
  }
}
