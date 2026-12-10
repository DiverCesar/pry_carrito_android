import '../../core/services/fcm_service.dart';
import '../../core/services/local_db_service.dart';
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
          body:
              'Recibimos tu orden por \$${order.total.toStringAsFixed(2)}. Te avisaremos cuando empiece a prepararse.',
          orderId: order.id,
          orderStatus: order.status,
          source: 'HTMLStore',
          isRead: false,
          receivedAt: DateTime.now(),
        );

    await _dbService.insertNotification(notification.toDbMap());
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

    await _dbService.insertNotification(notification.toDbMap());
    await _fcmService.emitForegroundNotification(notification);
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
          source: 'HTMLStore',
          isRead: false,
          receivedAt: DateTime.now(),
        );

    await _dbService.insertNotification(item.toDbMap());
    await _fcmService.emitForegroundNotification(item);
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

  @override
  Future<void> deleteNotification(String id) async {
    await _dbService.deleteNotification(id);
  }
}
