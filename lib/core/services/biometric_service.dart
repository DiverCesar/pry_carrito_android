import 'package:flutter/services.dart';

class BiometricService {
  static const _channel = MethodChannel('com.htmlstore.pry_carrito/hardware');

  Future<bool> authenticate({
    required String title,
    required String subtitle,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'authenticateBiometric',
        {'title': title, 'subtitle': subtitle},
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }
}
