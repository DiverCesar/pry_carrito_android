class AppConstants {
  AppConstants._();

  static const String appName = 'HTMLStore';
  static const String appVersion = '1.2.4+4';
  static const String appVersionDisplay = 'HTMLStore v1.2.4 (Build 4)';
  static const String fcmOffersTopic = 'htmlstore_offers';
  static const String applicationId = 'com.htmlstore.pry_carrito_android';
  static const double ivaRate = 0.15;

  static const String defaultApiBaseUrl = 'http://10.0.2.2:3000/api';

  static const List<String> orderStatuses = [
    'Registrado',
    'En preparación',
    'Listo',
    'Entregado',
  ];

  static const List<String> categoryTabs = [
    'Todos',
    'Consolas',
    'Accesorios',
    'Pokémon',
    'Celulares',
  ];

  static String mapCategoryTabToModel(String tab) {
    switch (tab) {
      case 'Consolas':
        return 'Consola';
      case 'Accesorios':
        return 'Accesorio';
      case 'Celulares':
        return 'Celular';
      default:
        return tab;
    }
  }
}
