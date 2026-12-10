import '../entities/order.dart';
import '../entities/push_notification_item.dart';

abstract class OrderRepository {
  Future<List<Order>> getOrders();

  Future<Order> createOrder(Order order);

  Future<Order> updateOrderStatus({
    required Order order,
    required String nextStatus,
  });

  Future<List<PushNotificationItem>> getNotifications();

  Future<PushNotificationItem> dispatchCustomPush({
    required String userId,
    required String title,
    required String body,
    String orderId = '',
    String orderStatus = '',
  });

  Future<void> markNotificationRead(String id);

  Future<void> markAllNotificationsRead();

  Future<void> deleteNotification(String id);
}
