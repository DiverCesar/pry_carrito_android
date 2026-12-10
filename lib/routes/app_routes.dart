import 'package:flutter/material.dart';

import '../domain/entities/product.dart';
import '../presentation/views/cart_view.dart';
import '../presentation/views/main_shell_view.dart';
import '../presentation/views/product_detail_view.dart';
import '../presentation/views/products_view.dart';
import '../presentation/views/splash_view.dart';

class AppRoutes {
  AppRoutes._();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case SplashView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SplashView(),
        );
      case MainShellView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const MainShellView(),
        );
      case ProductsView.routeName:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const ProductsView(),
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
