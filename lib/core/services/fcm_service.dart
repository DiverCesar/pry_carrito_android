import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/push_notification_item.dart';
import 'notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    debugPrint('[FCM Background] ${message.messageId} data=${message.data}');
  } catch (e) {
    debugPrint('[FCM Background] error: $e');
  }
}

class CloudDiagnosticResult {
  const CloudDiagnosticResult({
    required this.connected,
    required this.projectId,
    required this.firestoreActive,
    required this.fcmToken,
    required this.permissionGranted,
  });

  final bool connected;
  final String projectId;
  final bool firestoreActive;
  final String? fcmToken;
  final bool permissionGranted;
}

class FcmService {
  FcmService({required this.notificationService});

  static const _offersTopicPrefKey = 'htmlstore_offers_subscribed';

  final NotificationService notificationService;
  final StreamController<PushNotificationItem> _foregroundController =
      StreamController<PushNotificationItem>.broadcast();
  final StreamController<String> _tokenController =
      StreamController<String>.broadcast();

  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  StreamSubscription<String>? _onTokenRefreshSub;
  StreamSubscription<String>? _onLegacyTokenSub;

  String? _currentToken;
  bool _permissionGranted = false;
  bool _offersSubscribed = true;

  String? get currentToken => _currentToken;
  bool get permissionGranted => _permissionGranted;
  bool get offersSubscribed => _offersSubscribed;

  String get projectId {
    if (Firebase.apps.isEmpty) return 'htmlstore-espe-movil';
    return Firebase.app().options.projectId;
  }

  Stream<PushNotificationItem> get foregroundNotifications =>
      _foregroundController.stream;

  Stream<String> get tokenChanges => _tokenController.stream;

  Future<void> initialize() async {
    await notificationService.initialize();

    final prefs = await SharedPreferences.getInstance();
    _offersSubscribed = prefs.getBool(_offersTopicPrefKey) ?? true;

    if (Firebase.apps.isEmpty) return;

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permissionGranted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;

      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _onTokenRefreshSub?.cancel();
      _onTokenRefreshSub = messaging.onRegistered.listen((newToken) {
        if (newToken.isEmpty) return;
        _currentToken = newToken;
        if (!_tokenController.isClosed) {
          _tokenController.add(newToken);
        }
      });

      await _onLegacyTokenSub?.cancel();
      // ignore: deprecated_member_use
      _onLegacyTokenSub = messaging.onTokenRefresh.listen((newToken) {
        if (newToken.isEmpty) return;
        _currentToken = newToken;
        if (!_tokenController.isClosed) {
          _tokenController.add(newToken);
        }
      });

      await _resolveFcmToken(messaging);

      if (_offersSubscribed) {
        await messaging.subscribeToTopic(AppConstants.fcmOffersTopic);
      } else {
        await messaging.unsubscribeFromTopic(AppConstants.fcmOffersTopic);
      }

      _onMessageSub?.cancel();
      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        final notif = message.notification;
        final item = PushNotificationItem(
          id: message.messageId ?? 'fcm_${DateTime.now().millisecondsSinceEpoch}',
          userId: message.data['userId'] as String? ?? 'all',
          title: notif?.title ??
              (message.data['title'] as String? ?? 'Actualización HTMLStore'),
          body: notif?.body ??
              (message.data['body'] as String? ?? 'Tienes una novedad en tu cuenta.'),
          orderId: message.data['orderId'] as String? ?? '',
          orderStatus: message.data['orderStatus'] as String? ?? '',
          source: 'Firebase Cloud Messaging',
          isRead: false,
          receivedAt: DateTime.now(),
        );
        emitForegroundNotification(item);
      });

      _onOpenedSub?.cancel();
      _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final orderId = message.data['orderId'] as String? ?? '';
        final notif = message.notification;
        if (notif != null) {
          final item = PushNotificationItem(
            id: message.messageId ?? 'fcm_${DateTime.now().millisecondsSinceEpoch}',
            userId: message.data['userId'] as String? ?? 'all',
            title: notif.title ?? 'Pedido HTMLStore',
            body: notif.body ?? '',
            orderId: orderId,
            orderStatus: message.data['orderStatus'] as String? ?? '',
            source: 'Firebase Cloud Messaging',
            isRead: false,
            receivedAt: DateTime.now(),
          );
          if (!_foregroundController.isClosed) {
            _foregroundController.add(item);
          }
        }
      });
    } catch (e) {
      debugPrint('[FCM] initialize fallback: $e');
    }
  }

  Future<bool> syncOffersTopic(bool subscribed) async {
    _offersSubscribed = subscribed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_offersTopicPrefKey, subscribed);
    if (Firebase.apps.isEmpty) return true;
    try {
      final messaging = FirebaseMessaging.instance;
      if (subscribed) {
        await messaging.subscribeToTopic(AppConstants.fcmOffersTopic);
      } else {
        await messaging.unsubscribeFromTopic(AppConstants.fcmOffersTopic);
      }
      return true;
    } catch (e) {
      debugPrint('[FCM] topic sync error: $e');
      return false;
    }
  }

  Future<String?> _resolveFcmToken(FirebaseMessaging messaging) async {
    if (_currentToken != null && _currentToken!.isNotEmpty) {
      return _currentToken;
    }
    try {
      // ignore: deprecated_member_use
      final directToken = await messaging.getToken().timeout(
            const Duration(seconds: 4),
          );
      if (directToken != null && directToken.isNotEmpty) {
        _currentToken = directToken;
        if (!_tokenController.isClosed) {
          _tokenController.add(directToken);
        }
        return _currentToken;
      }
    } catch (e) {
      debugPrint('[FCM] getToken fallback error: $e');
    }

    try {
      final pending = messaging.onRegistered.first;
      await messaging.register();
      final fid = await pending.timeout(const Duration(seconds: 3));
      if (fid.isNotEmpty) {
        _currentToken = fid;
        if (!_tokenController.isClosed) {
          _tokenController.add(fid);
        }
      }
    } catch (e) {
      debugPrint('[FCM] register() fallback error: $e');
    }
    return _currentToken;
  }

  Future<CloudDiagnosticResult> runDiagnostics() async {
    if (Firebase.apps.isEmpty) {
      return const CloudDiagnosticResult(
        connected: false,
        projectId: 'htmlstore-espe-movil',
        firestoreActive: false,
        fcmToken: null,
        permissionGranted: false,
      );
    }

    var firestoreOk = false;
    try {
      await FirebaseFirestore.instance
          .collection('products')
          .limit(1)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 4));
      firestoreOk = true;
    } catch (e) {
      debugPrint('[CloudDiagnostics] Firestore ping failed: $e');
    }

    try {
      await _resolveFcmToken(FirebaseMessaging.instance);
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      _permissionGranted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {}

    return CloudDiagnosticResult(
      connected: firestoreOk,
      projectId: projectId,
      firestoreActive: firestoreOk,
      fcmToken: _currentToken,
      permissionGranted: _permissionGranted,
    );
  }

  Future<int> clearTemporaryCache() async {
    var freedBytes = 0;
    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            try {
              freedBytes += await entity.length();
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (e) {
      debugPrint('[Cache] clearTemporaryCache error: $e');
    }
    return freedBytes;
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
    _onMessageSub?.cancel();
    _onOpenedSub?.cancel();
    _onTokenRefreshSub?.cancel();
    _onLegacyTokenSub?.cancel();
    _foregroundController.close();
    _tokenController.close();
  }
}
