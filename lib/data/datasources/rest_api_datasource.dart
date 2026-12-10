import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/constants/app_constants.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/push_notification_item.dart';

class RestApiDatasource {
  RestApiDatasource({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? AppConstants.defaultApiBaseUrl;

  final http.Client _client;
  String _baseUrl;

  String get baseUrl => _baseUrl;

  void updateBaseUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isNotEmpty) {
      _baseUrl = trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }
  }

  Future<bool> hasInternetAccess() async {
    const hosts = ['firebase.google.com', 'google.com'];
    for (final host in hosts) {
      try {
        final result = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 3));
        if (result.isNotEmpty && result.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (e) {
        debugPrint('[Network] Lookup failed for $host: $e');
      }
    }
    return false;
  }

  Future<Map<String, dynamic>?> checkHealth() async {
    try {
      final resp = await _client
          .get(Uri.parse('$_baseUrl/health'))
          .timeout(const Duration(milliseconds: 1800));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[RestApi] Health check fallback: $e');
    }
    return null;
  }

  Future<PushNotificationItem?> postOrderAndNotify(Order order) async {
    try {
      final resp = await _client
          .post(
            Uri.parse('$_baseUrl/orders'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(order.toApiJson()),
          )
          .timeout(const Duration(milliseconds: 2200));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final push = decoded['push'] as Map<String, dynamic>?;
        final notif = push?['notification'] as Map<String, dynamic>?;
        if (notif != null) {
          return PushNotificationItem.fromMap(notif);
        }
      }
    } catch (e) {
      debugPrint('[RestApi] postOrder fallback: $e');
    }
    return null;
  }

  Future<PushNotificationItem?> patchOrderStatus({
    required String orderId,
    required String status,
  }) async {
    try {
      final resp = await _client
          .patch(
            Uri.parse('$_baseUrl/orders/$orderId/status'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'status': status}),
          )
          .timeout(const Duration(milliseconds: 2200));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final push = decoded['push'] as Map<String, dynamic>?;
        final notif = push?['notification'] as Map<String, dynamic>?;
        if (notif != null) {
          return PushNotificationItem.fromMap(notif);
        }
      }
    } catch (e) {
      debugPrint('[RestApi] patchOrderStatus fallback: $e');
    }
    return null;
  }

  Future<PushNotificationItem?> sendCustomPush({
    required String userId,
    required String title,
    required String body,
    required String orderId,
    required String orderStatus,
  }) async {
    try {
      final resp = await _client
          .post(
            Uri.parse('$_baseUrl/notifications/send'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': userId,
              'title': title,
              'body': body,
              'orderId': orderId,
              'orderStatus': orderStatus,
            }),
          )
          .timeout(const Duration(milliseconds: 2200));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final notif = decoded['notification'] as Map<String, dynamic>?;
        if (notif != null) {
          return PushNotificationItem.fromMap(notif);
        }
      }
    } catch (e) {
      debugPrint('[RestApi] sendCustomPush fallback: $e');
    }
    return null;
  }
}
