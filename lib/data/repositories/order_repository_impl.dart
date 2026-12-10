import '../../core/services/local_db_service.dart';
import '../../core/services/notification_service.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/push_notification_item.dart';
import '../../domain/repositories/order_repository.dart';
import '../datasources/rest_api_datasource.dart';

class OrderRepositoryImpl implements OrderRepository {
  OrderRepositoryImpl({
    required this._dbService,
    required this._restApi,
    required this._notificationService,
  });

  final LocalDbService _dbService;
  final RestApiDatasource _restApi;
  final NotificationService _notificationService;

  @override
  Future<List<Order>> getOrders() async {
    final rows = await _dbService.getOrders();
    return rows.map(Order.fromDbMap).toList();
  }

  @override
  Future<Order> createOrder(Order order) async {
    await _dbService.upsertOrder(order.toDbMap());

    final serverPush = await _restApi.postOrderAndNotify(order);
    final notification = serverPush ??
        PushNotificationItem(
          id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
          userId: order.userId,
          title: 'Pedido ${order.id} confirmado',
          body: 'Tu compra por \$${order.total.toStringAsFixed(2)} USD fue registrada.',
          orderId: order.id,
          orderStatus: order.status,
          source: 'Local + REST Fallback',
          isRead: false,
          receivedAt: DateTime.now(),
        );

    await _dbService.insertNotification(notification.toDbMap());
    await _notificationService.showOrderPush(
      id: DateTime.now().millisecondsSinceEpoch % 100000,
      title: notification.title,
      body: notification.body,
      payload: order.id,
    );

    return order;
  }

  @override
  Future<Order> updateOrderStatus({
    required Order order,
    required String nextStatus,
  }) async {
    final now = DateTime.now();
    await _dbService.updateOrderStatus(order.id, nextStatus, now.toIso8601String());

    final serverPush = await _restApi.patchOrderStatus(
      orderId: order.id,
      status: nextStatus,
    );

    final statusBodies = {
      'Registrado': 'Tu pedido ${order.id} fue registrado.',
      'En preparación': 'Estamos preparando tu pedido ${order.id} en bodega.',
      'Listo': '¡Tu pedido ${order.id} está listo para ${order.deliveryMode.toLowerCase()}!',
      'Entregado': 'Pedido ${order.id} entregado. ¡Gracias por elegir HTMLStore!',
    };

    final notification = serverPush ??
        PushNotificationItem(
          id: 'notif_${now.millisecondsSinceEpoch}',
          userId: order.userId,
          title: 'Pedido ${order.id}: $nextStatus',
          body: statusBodies[nextStatus] ?? 'Estado actualizado a $nextStatus.',
          orderId: order.id,
          orderStatus: nextStatus,
          source: 'Local + REST Fallback',
          isRead: false,
          receivedAt: now,
        );

    await _dbService.insertNotification(notification.toDbMap());
    await _notificationService.showOrderPush(
      id: now.millisecondsSinceEpoch % 100000,
      title: notification.title,
      body: notification.body,
      payload: order.id,
    );

    return order.copyWith(status: nextStatus, updatedAt: now);
  }

  @override
  Future<List<PushNotificationItem>> getNotifications() async {
    final rows = await _dbService.getNotifications();
    return rows.map(PushNotificationItem.fromMap).toList();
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
          source: 'Local Push Simulator',
          isRead: false,
          receivedAt: DateTime.now(),
        );

    await _dbService.insertNotification(item.toDbMap());
    await _notificationService.showOrderPush(
      id: DateTime.now().millisecondsSinceEpoch % 100000,
      title: item.title,
      body: item.body,
      payload: orderId,
    );
    return item;
  }

  @override
  Future<void> markNotificationRead(String id) async {
    await _dbService.markNotificationRead(id);
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await _dbService.markAllNotificationsRead();
  }
}
