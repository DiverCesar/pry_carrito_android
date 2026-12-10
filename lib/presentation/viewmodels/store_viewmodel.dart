import 'package:flutter/foundation.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/haptic_helper.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/catalog_repository.dart';

class StoreViewModel extends ChangeNotifier {
  StoreViewModel({required this._catalogRepository});

  final CatalogRepository _catalogRepository;

  List<Product> _products = List<Product>.from(Product.initialCatalog);
  final Set<int> _favoriteIds = {};
  Product? _selectedProduct;
  int _currentImageIndex = 0;
  String _searchQuery = '';
  String _selectedCategoryTab = 'Todos';
  bool _favoritesOnly = false;
  bool _isLoading = false;

  List<Product> get products => List.unmodifiable(_products);
  Set<int> get favoriteIds => Set.unmodifiable(_favoriteIds);
  Product? get selectedProduct => _selectedProduct;
  int get currentImageIndex => _currentImageIndex;
  String get searchQuery => _searchQuery;
  String get selectedCategoryTab => _selectedCategoryTab;
  bool get favoritesOnly => _favoritesOnly;
  bool get isLoading => _isLoading;

  List<Product> get filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    final targetCat = AppConstants.mapCategoryTabToModel(_selectedCategoryTab);
    return _products.where((p) {
      final matchesQuery =
          p.name.toLowerCase().contains(q) || p.sku.toLowerCase().contains(q);
      final matchesCat =
          _selectedCategoryTab == 'Todos' || p.category == targetCat;
      final matchesFav = !_favoritesOnly || _favoriteIds.contains(p.id);
      return matchesQuery && matchesCat && matchesFav;
    }).toList(growable: false);
  }

  Future<void> loadStore() async {
    _isLoading = true;
    notifyListeners();
    try {
      _products = await _catalogRepository.getProducts();
      final favs = await _catalogRepository.getFavorites();
      _favoriteIds
        ..clear()
        ..addAll(favs);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectCategoryTab(String tab) {
    if (_selectedCategoryTab == tab) return;
    _selectedCategoryTab = tab;
    HapticHelper.selection();
    notifyListeners();
  }

  void toggleFavoritesFilter() {
    _favoritesOnly = !_favoritesOnly;
    HapticHelper.selection();
    notifyListeners();
  }

  void setFavoritesOnly(bool value) {
    if (_favoritesOnly == value) return;
    _favoritesOnly = value;
    notifyListeners();
  }

  bool isFavorite(Product product) => _favoriteIds.contains(product.id);

  Future<bool> toggleFavorite(Product product) async {
    final added = _favoriteIds.add(product.id);
    if (!added) {
      _favoriteIds.remove(product.id);
    }
    notifyListeners();
    await HapticHelper.light();
    await _catalogRepository.setFavorite(product.id, added);
    return added;
  }

  void selectProduct(Product product) {
    _selectedProduct = product;
    _currentImageIndex = 0;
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
    await HapticHelper.medium();
    notifyListeners();
  }

  Future<void> updateProductStock(Product product, int nextStock) async {
    final safeStock = nextStock < 0 ? 0 : nextStock;
    await upsertProduct(product.copyWith(stock: safeStock));
  }

  Future<void> deleteProduct(int id) async {
    _favoriteIds.remove(id);
    await _catalogRepository.deleteProduct(id);
    _products = await _catalogRepository.getProducts();
    notifyListeners();
  }
}
