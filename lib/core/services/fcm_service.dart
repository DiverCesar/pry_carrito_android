import 'dart:async';

import '../../domain/entities/push_notification_item.dart';
import 'notification_service.dart';

class FcmService {
  FcmService({required this.notificationService});

  final NotificationService notificationService;
  final StreamController<PushNotificationItem> _foregroundController =
      StreamController<PushNotificationItem>.broadcast();

  Stream<PushNotificationItem> get foregroundNotifications =>
      _foregroundController.stream;

  Future<void> initialize() async {
    await notificationService.initialize();
  }

  Future<void> emitForegroundNotification(PushNotificationItem item) async {
    if (!_foregroundController.isClosed) {
      _foregroundController.add(item);
    }
    await notificationService.showOrderPush(
      id: DateTime.now().millisecondsSinceEpoch % 100000,
      title: item.title,
      body: item.body,
      payload: item.orderId,
    );
  }

  void dispose() {
    _foregroundController.close();
  }
}
