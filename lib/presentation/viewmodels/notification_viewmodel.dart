import 'package:flutter/foundation.dart';

import '../../domain/entities/push_notification_item.dart';
import '../../domain/repositories/order_repository.dart';

class NotificationViewModel extends ChangeNotifier {
  NotificationViewModel({required this._orderRepository});

  final OrderRepository _orderRepository;

  List<PushNotificationItem> _notifications = const [];

  List<PushNotificationItem> get notifications => _notifications;

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> refresh() async {
    _notifications = await _orderRepository.getNotifications();
    notifyListeners();
  }

  Future<void> markRead(String id) async {
    await _orderRepository.markNotificationRead(id);
    await refresh();
  }

  Future<void> markAllRead() async {
    await _orderRepository.markAllNotificationsRead();
    await refresh();
  }

  Future<void> deleteNotification(String id) async {
    await _orderRepository.deleteNotification(id);
    await refresh();
  }
}
