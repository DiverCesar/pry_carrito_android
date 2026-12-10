import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/push_notification_item.dart';
import '../../domain/repositories/order_repository.dart';

class NotificationViewModel extends ChangeNotifier {
  NotificationViewModel({required this._orderRepository});

  final OrderRepository _orderRepository;

  List<PushNotificationItem> _notifications = const [];
  AppUser? _boundUser;
  StreamSubscription<List<PushNotificationItem>>? _sub;

  List<PushNotificationItem> get notifications => _notifications;

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  void bindToUser(AppUser? user) {
    if (_boundUser?.id == user?.id && _sub != null) return;
    _boundUser = user;
    _sub?.cancel();
    _sub = null;

    if (user == null) {
      _notifications = const [];
      notifyListeners();
      return;
    }

    _sub = _orderRepository.watchNotifications(user).listen((items) {
      _notifications = items;
      notifyListeners();
    });
    unawaited(refresh(user: user));
  }

  Future<void> refresh({AppUser? user}) async {
    final target = user ?? _boundUser;
    _notifications = await _orderRepository.getNotifications(user: target);
    notifyListeners();
  }

  Future<void> markRead(String id) async {
    await _orderRepository.markNotificationRead(id, userId: _boundUser?.id);
    await refresh();
  }

  Future<void> markAllRead() async {
    await _orderRepository.markAllNotificationsRead(userId: _boundUser?.id);
    await refresh();
  }

  Future<PushNotificationItem?> deleteNotification(String id) async {
    final idx = _notifications.indexWhere((n) => n.id == id);
    final removed = idx == -1 ? null : _notifications[idx];
    await _orderRepository.deleteNotification(id, userId: _boundUser?.id);
    await refresh();
    return removed;
  }

  Future<void> restoreNotification(PushNotificationItem item) async {
    await _orderRepository.restoreNotification(item);
    await refresh();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
