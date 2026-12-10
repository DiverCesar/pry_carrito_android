import '../../core/services/local_db_service.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/catalog_repository.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  CatalogRepositoryImpl({required this._dbService});

  final LocalDbService _dbService;

  @override
  Future<List<Product>> getProducts() async {
    final rows = await _dbService.getProducts();
    if (rows.isEmpty) {
      for (final product in Product.initialCatalog) {
        await _dbService.upsertProduct(product.toDbMap());
      }
      return List<Product>.from(Product.initialCatalog);
    }
    return rows.map(Product.fromDbMap).toList();
  }

  @override
  Future<void> saveProduct(Product product) async {
    await _dbService.upsertProduct(product.toDbMap());
  }

  @override
  Future<void> deleteProduct(int id) async {
    await _dbService.deleteProduct(id);
  }

  @override
  Future<Set<int>> getFavorites() async {
    final ids = await _dbService.getFavorites();
    return ids.toSet();
  }

  @override
  Future<void> setFavorite(int productId, bool isFavorite) async {
    await _dbService.setFavorite(productId, isFavorite);
  }

  @override
  Future<Map<int, int>> getCartQuantities() async {
    return _dbService.getCart();
  }

  @override
  Future<void> setCartQuantity(int productId, int quantity) async {
    await _dbService.setCartQuantity(productId, quantity);
  }

  @override
  Future<void> clearCart() async {
    await _dbService.clearCart();
  }
}
