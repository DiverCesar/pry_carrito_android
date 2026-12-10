import 'package:flutter/services.dart';

class LocationAddressResult {
  const LocationAddressResult({
    required this.success,
    this.address,
    this.errorMessage,
  });

  final bool success;
  final String? address;
  final String? errorMessage;
}

class LocationService {
  static const _channel = MethodChannel('com.htmlstore.pry_carrito/hardware');

  Future<LocationAddressResult> getCurrentAddress() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getCurrentAddress');
      if (raw == null) {
        return const LocationAddressResult(
          success: false,
          errorMessage: 'No se pudo obtener la ubicación actual.',
        );
      }
      if (raw['ok'] == true) {
        return LocationAddressResult(
          success: true,
          address: raw['address'] as String? ?? '',
        );
      }
      return LocationAddressResult(
        success: false,
        errorMessage: raw['error'] as String? ?? 'Permiso o GPS no disponible.',
      );
    } catch (_) {
      return const LocationAddressResult(
        success: false,
        errorMessage: 'No se pudo consultar el GPS del dispositivo.',
      );
    }
  }
}
