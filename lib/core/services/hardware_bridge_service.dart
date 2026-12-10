import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class HardwareSpecs {
  const HardwareSpecs({
    required this.hasGyroscope,
    required this.hasAccelerometer,
    required this.hasCamera,
    required this.hasVibrator,
    required this.canAuthenticateBiometrics,
    required this.sdkInt,
    required this.deviceModel,
  });

  final bool hasGyroscope;
  final bool hasAccelerometer;
  final bool hasCamera;
  final bool hasVibrator;
  final bool canAuthenticateBiometrics;
  final int sdkInt;
  final String deviceModel;

  factory HardwareSpecs.fallback() => const HardwareSpecs(
        hasGyroscope: false,
        hasAccelerometer: false,
        hasCamera: false,
        hasVibrator: false,
        canAuthenticateBiometrics: false,
        sdkInt: 0,
        deviceModel: 'Desconocido',
      );
}

class SensorTelemetry {
  const SensorTelemetry({
    required this.available,
    required this.gx,
    required this.gy,
    required this.gz,
    required this.ax,
    required this.ay,
    required this.az,
    required this.magnitude,
  });

  final bool available;
  final double gx;
  final double gy;
  final double gz;
  final double ax;
  final double ay;
  final double az;
  final double magnitude;

  bool get isShake => available && magnitude > 17.5;
}

class HardwareBridgeService {
  static const _hardwareChannel = MethodChannel('com.htmlstore.pry_carrito/hardware');
  static const _sensorsChannel = EventChannel('com.htmlstore.pry_carrito/sensors');

  Stream<SensorTelemetry>? _sensorStream;

  Future<HardwareSpecs> getHardwareSpecs() async {
    try {
      final raw = await _hardwareChannel.invokeMapMethod<String, dynamic>('getHardwareSpecs');
      if (raw == null) return HardwareSpecs.fallback();
      return HardwareSpecs(
        hasGyroscope: raw['hasGyroscope'] == true,
        hasAccelerometer: raw['hasAccelerometer'] == true,
        hasCamera: raw['hasCamera'] == true,
        hasVibrator: raw['hasVibrator'] == true,
        canAuthenticateBiometrics: raw['canAuthenticateBiometrics'] == true,
        sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
        deviceModel: (raw['deviceModel'] as String?) ?? 'Android',
      );
    } catch (e) {
      debugPrint('[HardwareBridge] getHardwareSpecs fallback: $e');
      return HardwareSpecs.fallback();
    }
  }

  Future<void> vibrate(String type) async {
    try {
      await _hardwareChannel.invokeMethod('vibrate', {'type': type});
    } catch (_) {
      await HapticFeedback.lightImpact();
    }
  }

  Future<bool> authenticateBiometric({
    required String title,
    required String subtitle,
  }) async {
    try {
      final result = await _hardwareChannel.invokeMethod<bool>(
        'authenticateBiometric',
        {'title': title, 'subtitle': subtitle},
      );
      return result == true;
    } catch (e) {
      debugPrint('[HardwareBridge] authenticateBiometric error: $e');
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
      final ok = await _hardwareChannel.invokeMethod<bool>('shareFile', {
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
      final ok = await _hardwareChannel.invokeMethod<bool>('openPdfFile', {'path': path});
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Stream<SensorTelemetry> sensorStream() {
    _sensorStream ??= _sensorsChannel.receiveBroadcastStream().map((event) {
      final map = Map<String, dynamic>.from(event as Map);
      return SensorTelemetry(
        available: map['available'] == true,
        gx: (map['gx'] as num?)?.toDouble() ?? 0.0,
        gy: (map['gy'] as num?)?.toDouble() ?? 0.0,
        gz: (map['gz'] as num?)?.toDouble() ?? 0.0,
        ax: (map['ax'] as num?)?.toDouble() ?? 0.0,
        ay: (map['ay'] as num?)?.toDouble() ?? 0.0,
        az: (map['az'] as num?)?.toDouble() ?? 9.81,
        magnitude: (map['magnitude'] as num?)?.toDouble() ?? 9.81,
      );
    }).asBroadcastStream();
    return _sensorStream!;
  }
}
