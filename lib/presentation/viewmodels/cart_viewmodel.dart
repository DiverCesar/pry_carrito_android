import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/catalog_repository.dart';

class CartViewModel extends ChangeNotifier {
  CartViewModel({required this._catalogRepository});

  final CatalogRepository _catalogRepository;

  final Map<int, int> _quantities = {};

  Map<int, int> get quantities => Map.unmodifiable(_quantities);

  int get itemCount =>
      _quantities.values.fold(0, (total, qty) => total + qty);

  Future<void> loadCart() async {
    final saved = await _catalogRepository.getCartQuantities();
    _quantities
      ..clear()
      ..addAll(saved);
    notifyListeners();
  }

  double subtotalFor(List<Product> products) {
    return _quantities.entries.fold(0.0, (total, entry) {
      final idx = products.indexWhere((p) => p.id == entry.key);
      if (idx == -1) return total;
      return total + (products[idx].price * entry.value);
    });
  }

  double ivaFor(List<Product> products) =>
      subtotalFor(products) * AppConstants.ivaRate;

  double totalFor(List<Product> products) =>
      subtotalFor(products) + ivaFor(products);

  List<Product> itemsIn(List<Product> products) => products
      .where((p) => _quantities.containsKey(p.id))
      .toList(growable: false);

  Future<bool> addProduct(Product product, {int amount = 1}) async {
    final current = _quantities[product.id] ?? 0;
    if (product.stock < current + amount) {
      await HapticFeedback.heavyImpact();
      return false;
    }
    final next = current + amount;
    _quantities[product.id] = next;
    notifyListeners();
    await HapticFeedback.lightImpact();
    await _catalogRepository.setCartQuantity(product.id, next);
    return true;
  }

  Future<void> decreaseProduct(Product product) async {
    final current = _quantities[product.id] ?? 0;
    if (current <= 1) {
      _quantities.remove(product.id);
      await _catalogRepository.setCartQuantity(product.id, 0);
    } else {
      final next = current - 1;
      _quantities[product.id] = next;
      await _catalogRepository.setCartQuantity(product.id, next);
    }
    notifyListeners();
    await HapticFeedback.selectionClick();
  }

  Future<void> removeProduct(Product product) async {
    _quantities.remove(product.id);
    notifyListeners();
    await HapticFeedback.lightImpact();
    await _catalogRepository.setCartQuantity(product.id, 0);
  }

  Future<void> clearCart() async {
    _quantities.clear();
    await _catalogRepository.clearCart();
    notifyListeners();
  }
}
