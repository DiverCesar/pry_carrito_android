import '../entities/product.dart';

abstract class CatalogRepository {
  Future<List<Product>> getProducts();

  Future<void> saveProduct(Product product);

  Future<void> deleteProduct(int id);

  Future<Set<int>> getFavorites();

  Future<void> setFavorite(int productId, bool isFavorite);

  Future<Map<int, int>> getCartQuantities();

  Future<void> setCartQuantity(int productId, int quantity);

  Future<void> clearCart();
}
