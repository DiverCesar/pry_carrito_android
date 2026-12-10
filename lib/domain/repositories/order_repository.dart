import '../entities/app_user.dart';
import '../entities/order.dart';
import '../entities/push_notification_item.dart';

abstract class OrderRepository {
  Future<List<Order>> getOrders({AppUser? user});

  Stream<List<Order>> watchOrders(AppUser? user);

  Future<Order> createOrder(Order order);

  Future<Order> updateOrderStatus({
    required Order order,
    required String nextStatus,
  });

  Future<List<PushNotificationItem>> getNotifications({AppUser? user});

  Stream<List<PushNotificationItem>> watchNotifications(AppUser? user);

  Future<PushNotificationItem> dispatchCustomPush({
    required String userId,
    required String title,
    required String body,
    String orderId = '',
    String orderStatus = '',
  });

  Future<void> markNotificationRead(String id, {String? userId});

  Future<void> markAllNotificationsRead({String? userId});

  Future<void> deleteNotification(String id, {String? userId});

  Future<void> restoreNotification(PushNotificationItem item);
}
