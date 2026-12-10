import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/hardware_bridge_service.dart';
import '../../core/services/pdf_invoice_service.dart';
import '../../data/datasources/rest_api_datasource.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/push_notification_item.dart';
import '../../domain/repositories/order_repository.dart';
import '../../domain/usecases/place_order_usecase.dart';
import '../../domain/usecases/update_order_status_usecase.dart';

class OrderViewModel extends ChangeNotifier {
  OrderViewModel({
    required this._orderRepository,
    required this._placeOrderUseCase,
    required this._updateOrderStatusUseCase,
    required this._restApi,
    required this._hardwareService,
    required this._pdfInvoiceService,
  });

  final OrderRepository _orderRepository;
  final PlaceOrderUseCase _placeOrderUseCase;
  final UpdateOrderStatusUseCase _updateOrderStatusUseCase;
  final RestApiDatasource _restApi;
  final HardwareBridgeService _hardwareService;
  final PdfInvoiceService _pdfInvoiceService;

  static const _apiUrlPrefKey = 'htmlstore_rest_api_url';

  List<Order> _orders = const [];
  List<PushNotificationItem> _notifications = const [];
  bool _restServerOnline = false;
  bool _isProcessing = false;

  List<Order> get orders => _orders;
  List<PushNotificationItem> get notifications => _notifications;
  bool get restServerOnline => _restServerOnline;
  bool get isProcessing => _isProcessing;
  String get apiBaseUrl => _restApi.baseUrl;

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  List<Order> ordersForUser(AppUser? user) {
    if (user == null) return const [];
    if (user.isAdmin) return _orders;
    return _orders.where((o) => o.userId == user.id).toList(growable: false);
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_apiUrlPrefKey);
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _restApi.updateBaseUrl(savedUrl);
    }
    await Future.wait([
      refreshOrdersAndNotifications(),
      checkRestHealth(),
    ]);
  }

  Future<void> updateApiUrl(String url) async {
    _restApi.updateBaseUrl(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiUrlPrefKey, _restApi.baseUrl);
    await checkRestHealth();
  }

  Future<bool> checkRestHealth() async {
    final health = await _restApi.checkHealth();
    _restServerOnline = health != null;
    notifyListeners();
    return _restServerOnline;
  }

  Future<void> refreshOrdersAndNotifications() async {
    _orders = await _orderRepository.getOrders();
    _notifications = await _orderRepository.getNotifications();
    notifyListeners();
  }

  Future<Order> checkout({
    required AppUser user,
    required List<Product> products,
    required Map<int, int> cartQuantities,
    required String deliveryMode,
  }) async {
    _isProcessing = true;
    notifyListeners();
    try {
      final order = await _placeOrderUseCase.execute(
        user: user,
        products: products,
        cartQuantities: cartQuantities,
        ivaRate: AppConstants.ivaRate,
        deliveryMode: deliveryMode,
      );
      await _hardwareService.vibrate('success');
      await refreshOrdersAndNotifications();
      return order;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<Order> advanceOrderStatus({
    required AppUser actor,
    required Order order,
    required String nextStatus,
  }) async {
    _isProcessing = true;
    notifyListeners();
    try {
      final updated = await _updateOrderStatusUseCase.execute(
        actor: actor,
        order: order,
        nextStatus: nextStatus,
      );
      await _hardwareService.vibrate('medium');
      await refreshOrdersAndNotifications();
      return updated;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<void> sendTestPush({required String userId}) async {
    await _orderRepository.dispatchCustomPush(
      userId: userId,
      title: 'HTMLStore Alert · Promo Activa',
      body: 'Notificación de prueba recibida vía REST Push Dispatcher.',
      orderStatus: 'Listo',
    );
    await _hardwareService.vibrate('medium');
    await refreshOrdersAndNotifications();
  }

  Future<void> markNotificationRead(String id) async {
    await _orderRepository.markNotificationRead(id);
    await refreshOrdersAndNotifications();
  }

  Future<void> markAllRead() async {
    await _orderRepository.markAllNotificationsRead();
    await refreshOrdersAndNotifications();
  }

  Future<File> generateInvoiceFile({
    required Order order,
    required AppUser user,
  }) async {
    return _pdfInvoiceService.generateOrderInvoice(order: order, user: user);
  }

  Future<bool> shareInvoice({
    required Order order,
    required AppUser user,
  }) async {
    final file = await generateInvoiceFile(order: order, user: user);
    return _hardwareService.shareFile(
      path: file.path,
      subject: 'Factura HTMLStore ${order.id}',
      text: 'Comprobante de compra ${order.id} - Total \$${order.total.toStringAsFixed(2)} USD',
    );
  }

  Future<bool> openInvoice({
    required Order order,
    required AppUser user,
  }) async {
    final file = await generateInvoiceFile(order: order, user: user);
    return _hardwareService.openPdfFile(file.path);
  }
}
