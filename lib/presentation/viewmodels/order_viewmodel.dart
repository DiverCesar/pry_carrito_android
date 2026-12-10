import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/haptic_helper.dart';
import '../../core/services/hardware_bridge_service.dart';
import '../../core/services/pdf_invoice_service.dart';
import '../../data/datasources/rest_api_datasource.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/product.dart';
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
  bool _isConnected = true;
  bool _isProcessing = false;
  AppUser? _boundUser;
  StreamSubscription<List<Order>>? _ordersSub;

  List<Order> get orders => _orders;
  bool get isConnected => _isConnected;
  bool get isProcessing => _isProcessing;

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
    await Future.wait([refreshOrders(), checkConnectivity()]);
  }

  void bindToUser(AppUser? user) {
    if (_boundUser?.id == user?.id && _ordersSub != null) return;
    _boundUser = user;
    _ordersSub?.cancel();
    _ordersSub = null;

    if (user == null) {
      _orders = const [];
      notifyListeners();
      return;
    }

    _ordersSub = _orderRepository.watchOrders(user).listen((items) {
      _orders = items;
      notifyListeners();
    });
    unawaited(refreshOrders(user: user));
  }

  Future<bool> checkConnectivity() async {
    _isConnected = await _restApi.hasInternetAccess();
    notifyListeners();
    return _isConnected;
  }

  Future<void> refreshOrders({AppUser? user}) async {
    final target = user ?? _boundUser;
    _orders = await _orderRepository.getOrders(user: target);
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
      await HapticHelper.medium();
      await refreshOrders(user: user);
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
      await HapticHelper.medium();
      await refreshOrders(user: actor);
      return updated;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  Future<File> generateInvoiceFile({
    required Order order,
    required AppUser user,
  }) {
    return _pdfInvoiceService.generateOrderInvoice(order: order, user: user);
  }

  Future<NativeActionResult> shareInvoice({
    required Order order,
    required AppUser user,
  }) async {
    try {
      final file = await generateInvoiceFile(order: order, user: user);
      return await _hardwareService.shareFile(
        path: file.path,
        subject: 'Factura HTMLStore ${order.id}',
        text:
            'Comprobante de compra ${order.id} - \$${order.total.toStringAsFixed(2)}',
      );
    } catch (e) {
      return NativeActionResult(
        ok: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<NativeActionResult> openInvoice({
    required Order order,
    required AppUser user,
  }) async {
    try {
      final file = await generateInvoiceFile(order: order, user: user);
      return await _hardwareService.openPdfFile(file.path);
    } catch (e) {
      return NativeActionResult(
        ok: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  @override
  void dispose() {
    _ordersSub?.cancel();
    super.dispose();
  }
}
