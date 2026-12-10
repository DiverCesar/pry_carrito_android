class AppConstants {
  AppConstants._();

  static const String appName = 'HTMLStore';
  static const String appVersion = '1.0.0+1';
  static const String applicationId = 'com.htmlstore.pry_carrito_android';
  static const double ivaRate = 0.15;

  /// En emulador Android apunta al host local; editable en Ajustes.
  static const String defaultApiBaseUrl = 'http://10.0.2.2:3000/api';

  static const List<String> orderStatuses = [
    'Registrado',
    'En preparación',
    'Listo',
    'Entregado',
  ];

  static const List<String> categories = [
    'Todos',
    'Consola',
    'Accesorio',
    'Pokémon',
    'Celular',
  ];
}
