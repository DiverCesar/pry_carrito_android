import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/hardware_bridge_service.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/catalog_repository.dart';

class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({
    required this._catalogRepository,
    required this._hardwareService,
  });

  final CatalogRepository _catalogRepository;
  final HardwareBridgeService _hardwareService;

  List<Product> _products = List<Product>.from(Product.initialCatalog);
  final Set<int> _favoriteIds = {};
  final Map<int, int> _cartQuantities = {};
  Product? _selectedProduct;
  int _currentImageIndex = 0;
  bool _isLoading = false;

  List<Product> get products => List.unmodifiable(_products);
  Set<int> get favoriteIds => Set.unmodifiable(_favoriteIds);
  Map<int, int> get cartQuantities => Map.unmodifiable(_cartQuantities);
  Product? get selectedProduct => _selectedProduct;
  int get currentImageIndex => _currentImageIndex;
  bool get isLoading => _isLoading;

  int get cartItemCount =>
      _cartQuantities.values.fold(0, (total, quantity) => total + quantity);

  double get cartSubtotal => _cartQuantities.entries.fold(0.0, (total, entry) {
        final idx = _products.indexWhere((p) => p.id == entry.key);
        if (idx == -1) return total;
        return total + (_products[idx].price * entry.value);
      });

  double get cartIva => cartSubtotal * AppConstants.ivaRate;

  double get cartTotal => cartSubtotal + cartIva;

  List<Product> get cartProducts => _products
      .where((product) => _cartQuantities.containsKey(product.id))
      .toList(growable: false);

  Future<void> loadCatalog() async {
    _isLoading = true;
    notifyListeners();
    try {
      _products = await _catalogRepository.getProducts();
      final favs = await _catalogRepository.getFavorites();
      _favoriteIds
        ..clear()
        ..addAll(favs);
      final cart = await _catalogRepository.getCartQuantities();
      _cartQuantities
        ..clear()
        ..addAll(cart);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool isFavorite(Product product) => _favoriteIds.contains(product.id);

  Future<void> toggleFavorite(Product product) async {
    final added = _favoriteIds.add(product.id);
    if (!added) {
      _favoriteIds.remove(product.id);
    }
    notifyListeners();
    await _hardwareService.vibrate('light');
    await _catalogRepository.setFavorite(product.id, added);
  }

  void selectProduct(Product product) {
    _selectedProduct = product;
    _currentImageIndex = 0;
    notifyListeners();
  }

  Future<bool> addToCart(Product product) async {
    final currentQty = _cartQuantities[product.id] ?? 0;
    if (product.stock <= currentQty) {
      await _hardwareService.vibrate('heavy');
      return false;
    }
    final nextQty = currentQty + 1;
    _cartQuantities[product.id] = nextQty;
    notifyListeners();
    await _hardwareService.vibrate('light');
    await _catalogRepository.setCartQuantity(product.id, nextQty);
    return true;
  }

  Future<void> decreaseCartQuantity(Product product) async {
    final currentQty = _cartQuantities[product.id] ?? 0;
    if (currentQty <= 1) {
      _cartQuantities.remove(product.id);
      await _catalogRepository.setCartQuantity(product.id, 0);
    } else {
      final nextQty = currentQty - 1;
      _cartQuantities[product.id] = nextQty;
      await _catalogRepository.setCartQuantity(product.id, nextQty);
    }
    notifyListeners();
    await _hardwareService.vibrate('light');
  }

  Future<void> removeProductFromCart(Product product) async {
    _cartQuantities.remove(product.id);
    notifyListeners();
    await _hardwareService.vibrate('medium');
    await _catalogRepository.setCartQuantity(product.id, 0);
  }

  Future<void> clearCartLocalState() async {
    _cartQuantities.clear();
    await _catalogRepository.clearCart();
    _products = await _catalogRepository.getProducts();
    notifyListeners();
  }

  void setCurrentImageIndex(int index) {
    final imageCount = _selectedProduct?.galleryImages.length ?? 0;
    if (index < 0 || index >= imageCount || index == _currentImageIndex) {
      return;
    }
    _currentImageIndex = index;
    notifyListeners();
  }

  Future<void> upsertProduct(Product product) async {
    await _catalogRepository.saveProduct(product);
    _products = await _catalogRepository.getProducts();
    if (_selectedProduct?.id == product.id) {
      _selectedProduct = product;
    }
    await _hardwareService.vibrate('success');
    notifyListeners();
  }

  Future<void> deleteProduct(int id) async {
    _favoriteIds.remove(id);
    _cartQuantities.remove(id);
    await _catalogRepository.deleteProduct(id);
    _products = await _catalogRepository.getProducts();
    notifyListeners();
  }
}
