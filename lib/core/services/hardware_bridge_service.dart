import 'package:flutter/services.dart';

class HardwareSpecs {
  const HardwareSpecs({
    required this.hasCamera,
    required this.hasLocation,
    required this.hasVibrator,
    required this.canAuthenticateBiometrics,
    required this.sdkInt,
    required this.deviceModel,
  });

  final bool hasCamera;
  final bool hasLocation;
  final bool hasVibrator;
  final bool canAuthenticateBiometrics;
  final int sdkInt;
  final String deviceModel;

  factory HardwareSpecs.fallback() => const HardwareSpecs(
        hasCamera: false,
        hasLocation: false,
        hasVibrator: false,
        canAuthenticateBiometrics: false,
        sdkInt: 0,
        deviceModel: 'Android',
      );
}

class HardwareBridgeService {
  static const _channel = MethodChannel('com.htmlstore.pry_carrito/hardware');

  Future<HardwareSpecs> getHardwareSpecs() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getHardwareSpecs');
      if (raw == null) return HardwareSpecs.fallback();
      return HardwareSpecs(
        hasCamera: raw['hasCamera'] == true,
        hasLocation: raw['hasLocation'] == true,
        hasVibrator: raw['hasVibrator'] == true,
        canAuthenticateBiometrics: raw['canAuthenticateBiometrics'] == true,
        sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
        deviceModel: (raw['deviceModel'] as String?) ?? 'Android',
      );
    } catch (_) {
      return HardwareSpecs.fallback();
    }
  }

  Future<void> vibrate(String type) async {
    try {
      await _channel.invokeMethod('vibrate', {'type': type});
    } catch (_) {
      await HapticFeedback.lightImpact();
    }
  }

  Future<bool> shareText({required String subject, required String text}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {
        'subject': subject,
        'text': text,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shareFile({
    required String path,
    required String subject,
    String text = '',
    String mimeType = 'application/pdf',
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareFile', {
        'path': path,
        'mimeType': mimeType,
        'subject': subject,
        'text': text,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openPdfFile(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openPdfFile', {'path': path});
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}
