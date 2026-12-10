import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' as fs;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../core/services/fcm_service.dart';
import '../../core/services/local_db_service.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/push_notification_item.dart';
import '../../domain/repositories/order_repository.dart';
import '../datasources/rest_api_datasource.dart';

class OrderRepositoryImpl implements OrderRepository {
  OrderRepositoryImpl({
    required this._dbService,
    required this._restApi,
    required this._fcmService,
  });

  final LocalDbService _dbService;
  final RestApiDatasource _restApi;
  final FcmService _fcmService;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  Order _orderFromFirestore(fs.DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final rawItems = (data['items'] as List<dynamic>? ?? [])
        .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(growable: false);
    final created = data['createdAt'] is fs.Timestamp
        ? (data['createdAt'] as fs.Timestamp).toDate()
        : DateTime.tryParse(data['createdAt'] as String? ?? '') ?? DateTime.now();
    final updated = data['updatedAt'] is fs.Timestamp
        ? (data['updatedAt'] as fs.Timestamp).toDate()
        : DateTime.tryParse(data['updatedAt'] as String? ?? '') ?? created;

    return Order(
      id: data['id'] as String? ?? doc.id,
      userId: data['userId'] as String? ?? '',
      userName: data['userName'] as String? ?? 'Cliente',
      items: rawItems,
      subtotal: (data['subtotal'] as num?)?.toDouble() ?? 0.0,
      iva: (data['iva'] as num?)?.toDouble() ?? 0.0,
      total: (data['total'] as num?)?.toDouble() ?? 0.0,
      status: data['status'] as String? ?? 'Registrado',
      deliveryMode: data['deliveryMode'] as String? ?? 'Retiro en tienda',
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  Future<List<Order>> getOrders({AppUser? user}) async {
    if (_firebaseReady && FirebaseAuth.instance.currentUser != null && user != null) {
      try {
        final col = fs.FirebaseFirestore.instance.collection('orders');
        final query = user.isAdmin
            ? col.orderBy('createdAt', descending: true)
            : col.where('userId', isEqualTo: user.id);
        final snap = await query.get().timeout(const Duration(seconds: 5));
        final orders = snap.docs.map(_orderFromFirestore).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        for (final o in orders) {
          await _dbService.upsertOrder(o.toDbMap());
        }
        return orders;
      } catch (e) {
        debugPrint('[Firestore] getOrders fallback to SQLite: $e');
      }
    }

    final rows = await _dbService.getOrders();
    return rows.map(Order.fromDbMap).toList();
  }

  @override
  Stream<List<Order>> watchOrders(AppUser? user) {
    if (!_firebaseReady || FirebaseAuth.instance.currentUser == null || user == null) {
      return const Stream.empty();
    }
    final col = fs.FirebaseFirestore.instance.collection('orders');
    final query = user.isAdmin
        ? col.orderBy('createdAt', descending: true)
        : col.where('userId', isEqualTo: user.id);
    return query.snapshots().map((snap) {
      final orders = snap.docs.map(_orderFromFirestore).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return orders;
    });
  }

  @override
  Future<Order> createOrder(Order order) async {
    await _dbService.upsertOrder(order.toDbMap());

    if (_firebaseReady && FirebaseAuth.instance.currentUser != null) {
      try {
        await fs.FirebaseFirestore.instance
            .collection('orders')
            .doc(order.id)
            .set({
          'id': order.id,
          'userId': order.userId,
          'userName': order.userName,
          'items': order.items.map((e) => e.toJson()).toList(),
          'subtotal': order.subtotal,
          'iva': order.iva,
          'total': order.total,
          'status': order.status,
          'deliveryMode': order.deliveryMode,
          'createdAt': fs.Timestamp.fromDate(order.createdAt),
          'updatedAt': fs.Timestamp.fromDate(order.updatedAt),
        });
      } catch (e) {
        debugPrint('[Firestore] createOrder warning: $e');
      }
    }

    final serverPush = await _restApi.postOrderAndNotify(order);
    final notification = serverPush ??
        PushNotificationItem(
          id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
          userId: order.userId,
          title: 'Pedido ${order.id} confirmado',
          body:
              'Recibimos tu orden por \$${order.total.toStringAsFixed(2)}. Te avisaremos cuando empiece a prepararse.',
          orderId: order.id,
          orderStatus: order.status,
          source: 'HTMLStore',
          isRead: false,
          receivedAt: DateTime.now(),
        );

    await _saveNotificationEverywhere(notification);
    await _fcmService.emitForegroundNotification(notification);
    return order;
  }

  @override
  Future<Order> updateOrderStatus({
    required Order order,
    required String nextStatus,
  }) async {
    final now = DateTime.now();
    await _dbService.updateOrderStatus(order.id, nextStatus, now.toIso8601String());

    if (_firebaseReady && FirebaseAuth.instance.currentUser != null) {
      try {
        await fs.FirebaseFirestore.instance
            .collection('orders')
            .doc(order.id)
            .update({
          'status': nextStatus,
          'updatedAt': fs.Timestamp.fromDate(now),
        });
      } catch (e) {
        debugPrint('[Firestore] updateOrderStatus warning: $e');
      }
    }

    final serverPush = await _restApi.patchOrderStatus(
      orderId: order.id,
      status: nextStatus,
    );

    final firstProductName =
        order.items.isNotEmpty ? order.items.first.productName : 'tu pedido';
    final (title, body) = switch (nextStatus) {
      'Registrado' => (
          'Pedido ${order.id} confirmado',
          'Recibimos tu orden por \$${order.total.toStringAsFixed(2)}. Te avisaremos cuando empiece a prepararse.',
        ),
      'En preparación' => (
          'Tu pedido está en preparación',
          'Estamos alistando tu $firstProductName.',
        ),
      'Listo' => (
          '¡Pedido listo!',
          'Tu orden ${order.id} ya está lista para entrega.',
        ),
      _ => (
          'Pedido entregado',
          'Gracias por comprar en HTMLStore.',
        ),
    };

    final notification = serverPush ??
        PushNotificationItem(
          id: 'notif_${now.millisecondsSinceEpoch}',
          userId: order.userId,
          title: title,
          body: body,
          orderId: order.id,
          orderStatus: nextStatus,
          source: 'HTMLStore',
          isRead: false,
          receivedAt: now,
        );

    await _saveNotificationEverywhere(notification);
    await _fcmService.emitForegroundNotification(notification);
    return order.copyWith(status: nextStatus, updatedAt: now);
  }

  Future<void> _saveNotificationEverywhere(PushNotificationItem item) async {
    await _dbService.insertNotification(item.toDbMap());
    if (_firebaseReady &&
        FirebaseAuth.instance.currentUser != null &&
        item.userId.isNotEmpty &&
        item.userId != 'all') {
      try {
        await fs.FirebaseFirestore.instance
            .collection('users')
            .doc(item.userId)
            .collection('notifications')
            .doc(item.id)
            .set({
          'userId': item.userId,
          'orderId': item.orderId,
          'orderStatus': item.orderStatus,
          'title': item.title,
          'body': item.body,
          'type': 'order',
          'read': item.isRead,
          'isRead': item.isRead,
          'source': item.source,
          'createdAt': fs.Timestamp.fromDate(item.receivedAt),
          'receivedAt': fs.Timestamp.fromDate(item.receivedAt),
        });
      } catch (e) {
        debugPrint('[Firestore] saveNotification warning: $e');
      }
    }
  }

  PushNotificationItem _notifFromFirestore(
    fs.DocumentSnapshot<Map<String, dynamic>> doc, {
    String? fallbackUserId,
  }) {
    final data = doc.data() ?? {};
    final ts = data['createdAt'] ?? data['receivedAt'];
    final dt = ts is fs.Timestamp
        ? ts.toDate()
        : DateTime.tryParse(ts as String? ?? '') ?? DateTime.now();
    return PushNotificationItem(
      id: doc.id,
      userId: data['userId'] as String? ?? (fallbackUserId ?? 'all'),
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      orderId: data['orderId'] as String? ?? '',
      orderStatus: data['orderStatus'] as String? ?? '',
      source: data['source'] as String? ?? 'Firebase',
      isRead: (data['isRead'] ?? data['read']) == true,
      receivedAt: dt,
    );
  }

  @override
  Future<List<PushNotificationItem>> getNotifications({AppUser? user}) async {
    final items = <String, PushNotificationItem>{};

    final localRows = await _dbService.getNotifications();
    for (final row in localRows) {
      final item = PushNotificationItem.fromMap(row);
      if (user == null || item.userId == user.id || item.userId == 'all') {
        items[item.id] = item;
      }
    }

    if (_firebaseReady && FirebaseAuth.instance.currentUser != null && user != null) {
      try {
        final col = fs.FirebaseFirestore.instance
            .collection('users')
            .doc(user.id)
            .collection('notifications');
        final snap = await col.get().timeout(const Duration(seconds: 5));
        for (final doc in snap.docs) {
          final parsed = _notifFromFirestore(doc, fallbackUserId: user.id);
          items[parsed.id] = parsed;
        }
        if (user.offersSubscribed) {
          final offersSnap = await fs.FirebaseFirestore.instance
              .collection('broadcast_notifications')
              .limit(15)
              .get()
              .timeout(const Duration(seconds: 4));
          for (final doc in offersSnap.docs) {
            final parsed = _notifFromFirestore(doc, fallbackUserId: 'all');
            items[parsed.id] = parsed;
          }
        }
      } catch (e) {
        debugPrint('[Firestore] getNotifications warning: $e');
      }
    }

    final result = items.values.toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return result;
  }

  @override
  Stream<List<PushNotificationItem>> watchNotifications(AppUser? user) {
    if (!_firebaseReady || FirebaseAuth.instance.currentUser == null || user == null) {
      return const Stream.empty();
    }
    return fs.FirebaseFirestore.instance
        .collection('users')
        .doc(user.id)
        .collection('notifications')
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => _notifFromFirestore(d, fallbackUserId: user.id))
          .toList()
        ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
      return list;
    });
  }

  @override
  Future<PushNotificationItem> dispatchCustomPush({
    required String userId,
    required String title,
    required String body,
    String orderId = '',
    String orderStatus = '',
  }) async {
    final serverPush = await _restApi.sendCustomPush(
      userId: userId,
      title: title,
      body: body,
      orderId: orderId,
      orderStatus: orderStatus,
    );

    final item = serverPush ??
        PushNotificationItem(
          id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
          userId: userId,
          title: title,
          body: body,
          orderId: orderId,
          orderStatus: orderStatus,
          source: 'HTMLStore',
          isRead: false,
          receivedAt: DateTime.now(),
        );

    await _saveNotificationEverywhere(item);
    await _fcmService.emitForegroundNotification(item);
    return item;
  }

  @override
  Future<void> markNotificationRead(String id, {String? userId}) async {
    await _dbService.markNotificationRead(id);
    if (_firebaseReady &&
        FirebaseAuth.instance.currentUser != null &&
        userId != null &&
        userId.isNotEmpty) {
      try {
        await fs.FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .doc(id)
            .update({'read': true, 'isRead': true});
      } catch (_) {}
    }
  }

  @override
  Future<void> markAllNotificationsRead({String? userId}) async {
    await _dbService.markAllNotificationsRead();
    if (_firebaseReady &&
        FirebaseAuth.instance.currentUser != null &&
        userId != null &&
        userId.isNotEmpty) {
      try {
        final col = fs.FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications');
        final unread = await col.where('isRead', isEqualTo: false).get();
        for (final doc in unread.docs) {
          await doc.reference.update({'read': true, 'isRead': true});
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> deleteNotification(String id, {String? userId}) async {
    await _dbService.deleteNotification(id);
    if (_firebaseReady &&
        FirebaseAuth.instance.currentUser != null &&
        userId != null &&
        userId.isNotEmpty) {
      try {
        await fs.FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .doc(id)
            .delete();
      } catch (_) {}
    }
  }

  @override
  Future<void> restoreNotification(PushNotificationItem item) async {
    await _saveNotificationEverywhere(item);
  }
}
