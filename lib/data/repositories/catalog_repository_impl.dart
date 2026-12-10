import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../core/services/local_db_service.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/catalog_repository.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  CatalogRepositoryImpl({required this._dbService});

  final LocalDbService _dbService;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  @override
  Future<List<Product>> getProducts() async {
    if (_firebaseReady) {
      try {
        final col = FirebaseFirestore.instance.collection('products');
        final snap = await col.get().timeout(const Duration(seconds: 5));
        if (snap.docs.isNotEmpty) {
          final remoteProducts = snap.docs.map((doc) {
            final data = doc.data();
            final rawId = data['id'];
            final parsedId = rawId is num
                ? rawId.toInt()
                : int.tryParse(doc.id) ?? doc.id.hashCode.abs();
            final gallery = (data['galleryPaths'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList(growable: false) ??
                _fallbackGalleryForId(parsedId);
            return Product(
              id: parsedId,
              sku: data['sku'] as String? ?? 'SKU-$parsedId',
              name: data['name'] as String? ?? '',
              price: (data['price'] as num?)?.toDouble() ?? 0.0,
              category: data['category'] as String? ?? 'Consola',
              stock: (data['stock'] as num?)?.toInt() ?? 0,
              description: data['description'] as String? ?? '',
              galleryPaths: gallery,
              featured: data['featured'] == true,
            );
          }).toList()
            ..sort((a, b) => a.id.compareTo(b.id));

          for (final product in remoteProducts) {
            await _dbService.upsertProduct(product.toDbMap());
          }
          return remoteProducts;
        } else if (FirebaseAuth.instance.currentUser != null) {
          await _seedFirestoreIfAdmin(col);
        }
      } catch (e) {
        debugPrint('[Firestore] getProducts fallback to SQLite: $e');
      }
    }

    final rows = await _dbService.getProducts();
    if (rows.isEmpty) {
      for (final product in Product.initialCatalog) {
        await _dbService.upsertProduct(product.toDbMap());
      }
      return List<Product>.from(Product.initialCatalog);
    }
    return rows.map(Product.fromDbMap).toList();
  }

  List<String> _fallbackGalleryForId(int id) {
    final idx = Product.initialCatalog.indexWhere((p) => p.id == id);
    if (idx != -1) return Product.initialCatalog[idx].galleryPaths;
    return const ['lib/assets/img/logo.png'];
  }

  Future<void> _seedFirestoreIfAdmin(
    CollectionReference<Map<String, dynamic>> col,
  ) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final role = userDoc.data()?['role'] ?? userDoc.data()?['rol'];
      if (role != 'admin') return;
      for (final product in Product.initialCatalog) {
        await col.doc('${product.id}').set(_toFirestoreMap(product));
      }
    } catch (e) {
      debugPrint('[Firestore] Seed products skipped: $e');
    }
  }

  Map<String, dynamic> _toFirestoreMap(Product product) {
    return {
      'id': product.id,
      'sku': product.sku,
      'name': product.name,
      'price': product.price,
      'category': product.category,
      'stock': product.stock,
      'description': product.description,
      'featured': product.featured,
      'galleryPaths': product.galleryPaths.take(10).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  Future<void> saveProduct(Product product) async {
    await _dbService.upsertProduct(product.toDbMap());
    if (_firebaseReady && FirebaseAuth.instance.currentUser != null) {
      try {
        await FirebaseFirestore.instance
            .collection('products')
            .doc('${product.id}')
            .set(_toFirestoreMap(product), SetOptions(merge: true));
      } catch (e) {
        debugPrint('[Firestore] saveProduct warning: $e');
      }
    }
  }

  @override
  Future<void> deleteProduct(int id) async {
    await _dbService.deleteProduct(id);
    if (_firebaseReady && FirebaseAuth.instance.currentUser != null) {
      try {
        await FirebaseFirestore.instance
            .collection('products')
            .doc('$id')
            .delete();
      } catch (e) {
        debugPrint('[Firestore] deleteProduct warning: $e');
      }
    }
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
