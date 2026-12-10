import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class LocalDbService {
  static const _channel = MethodChannel('com.htmlstore.pry_carrito/sqlite');

  Future<List<Map<String, dynamic>>> getUsers() async {
    try {
      final rows = await _channel.invokeListMethod<dynamic>('getUsers');
      return (rows ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('[LocalDb] getUsers fallback: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> findUserByEmail(String email) async {
    try {
      final row = await _channel.invokeMapMethod<String, dynamic>(
        'findUserByEmail',
        {'email': email},
      );
      return row;
    } catch (_) {
      return null;
    }
  }

  Future<void> upsertUser(Map<String, dynamic> user) async {
    try {
      await _channel.invokeMethod('upsertUser', user);
    } catch (e) {
      debugPrint('[LocalDb] upsertUser error: $e');
    }
  }

  Future<void> deleteUser(String userId) async {
    try {
      await _channel.invokeMethod('deleteUser', {'userId': userId});
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    try {
      final rows = await _channel.invokeListMethod<dynamic>('getProducts');
      return (rows ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> upsertProduct(Map<String, dynamic> product) async {
    try {
      await _channel.invokeMethod('upsertProduct', product);
    } catch (e) {
      debugPrint('[LocalDb] upsertProduct error: $e');
    }
  }

  Future<void> deleteProduct(int id) async {
    try {
      await _channel.invokeMethod('deleteProduct', {'id': id});
    } catch (_) {}
  }

  Future<List<int>> getFavorites() async {
    try {
      final list = await _channel.invokeListMethod<dynamic>('getFavorites');
      return (list ?? []).map((e) => (e as num).toInt()).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setFavorite(int productId, bool isFavorite) async {
    try {
      await _channel.invokeMethod('setFavorite', {
        'productId': productId,
        'isFavorite': isFavorite,
      });
    } catch (_) {}
  }

  Future<Map<int, int>> getCart() async {
    try {
      final map = await _channel.invokeMapMethod<dynamic, dynamic>('getCart');
      if (map == null) return {};
      return map.map(
        (key, value) => MapEntry((key as num).toInt(), (value as num).toInt()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> setCartQuantity(int productId, int quantity) async {
    try {
      await _channel.invokeMethod('setCartQuantity', {
        'productId': productId,
        'quantity': quantity,
      });
    } catch (_) {}
  }

  Future<void> clearCart() async {
    try {
      await _channel.invokeMethod('clearCart');
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    try {
      final rows = await _channel.invokeListMethod<dynamic>('getOrders');
      return (rows ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> upsertOrder(Map<String, dynamic> order) async {
    try {
      await _channel.invokeMethod('upsertOrder', order);
    } catch (e) {
      debugPrint('[LocalDb] upsertOrder error: $e');
    }
  }

  Future<void> updateOrderStatus(String orderId, String status, String updatedAt) async {
    try {
      await _channel.invokeMethod('updateOrderStatus', {
        'orderId': orderId,
        'status': status,
        'updatedAt': updatedAt,
      });
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    try {
      final rows = await _channel.invokeListMethod<dynamic>('getNotifications');
      return (rows ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> insertNotification(Map<String, dynamic> notification) async {
    try {
      await _channel.invokeMethod('insertNotification', notification);
    } catch (_) {}
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await _channel.invokeMethod('markNotificationRead', {'id': id});
    } catch (_) {}
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _channel.invokeMethod('markAllNotificationsRead');
    } catch (_) {}
  }

  Future<void> deleteNotification(String id) async {
    try {
      await _channel.invokeMethod('deleteNotification', {'id': id});
    } catch (_) {}
  }
}
