import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pry_carrito_android/core/constants/app_constants.dart';
import 'package:pry_carrito_android/core/errors/app_exception.dart';
import 'package:pry_carrito_android/core/services/biometric_service.dart';
import 'package:pry_carrito_android/core/services/fcm_service.dart';
import 'package:pry_carrito_android/core/services/haptic_helper.dart';
import 'package:pry_carrito_android/core/services/hardware_bridge_service.dart';
import 'package:pry_carrito_android/core/services/location_service.dart';
import 'package:pry_carrito_android/core/services/notification_service.dart';
import 'package:pry_carrito_android/core/services/pdf_invoice_service.dart';
import 'package:pry_carrito_android/core/theme/app_theme.dart';
import 'package:pry_carrito_android/core/utils/password_hasher.dart';
import 'package:pry_carrito_android/data/datasources/rest_api_datasource.dart';
import 'package:pry_carrito_android/domain/entities/app_user.dart';
import 'package:pry_carrito_android/domain/entities/order.dart';
import 'package:pry_carrito_android/domain/entities/product.dart';
import 'package:pry_carrito_android/domain/entities/push_notification_item.dart';
import 'package:pry_carrito_android/domain/repositories/auth_repository.dart';
import 'package:pry_carrito_android/domain/repositories/catalog_repository.dart';
import 'package:pry_carrito_android/domain/repositories/order_repository.dart';
import 'package:pry_carrito_android/domain/usecases/place_order_usecase.dart';
import 'package:pry_carrito_android/domain/usecases/update_order_status_usecase.dart';
import 'package:pry_carrito_android/presentation/viewmodels/auth_viewmodel.dart';
import 'package:pry_carrito_android/presentation/viewmodels/cart_viewmodel.dart';
import 'package:pry_carrito_android/presentation/viewmodels/notification_viewmodel.dart';
import 'package:pry_carrito_android/presentation/viewmodels/order_viewmodel.dart';
import 'package:pry_carrito_android/presentation/viewmodels/store_viewmodel.dart';
import 'package:pry_carrito_android/presentation/viewmodels/theme_viewmodel.dart';
import 'package:pry_carrito_android/presentation/views/product_detail/product_detail_view.dart';
import 'package:pry_carrito_android/presentation/views/settings/settings_view.dart';
import 'package:pry_carrito_android/presentation/widgets/product_card.dart';
import 'package:pry_carrito_android/routes/app_routes.dart';

class _FakeHardwareService extends HardwareBridgeService {
  @override
  Future<HardwareSpecs> getHardwareSpecs() async => HardwareSpecs.fallback();

  @override
  Future<bool> areNotificationsEnabled() async => true;
}

class _FakeFcmService extends FcmService {
  _FakeFcmService() : super(notificationService: NotificationService());

  @override
  Future<CloudDiagnosticResult> runDiagnostics() async =>
      const CloudDiagnosticResult(
        connected: true,
        projectId: 'htmlstore-espe-movil',
        firestoreActive: true,
        fcmToken: 'test-token',
        permissionGranted: true,
      );
}

class _FakeAuthRepo implements AuthRepository {
  AppUser? activeUser;

  @override
  Future<void> seedDefaultAccounts() async {}

  @override
  Future<AppUser?> getCurrentSessionUser() async => activeUser;

  @override
  Future<AppUser> login({required String email, required String password}) async =>
      activeUser!;

  @override
  Future<AppUser> signInWithGoogle() async => activeUser!;

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String address,
    String? avatarPath,
  }) async =>
      activeUser!;

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> updateFcmToken(String userId, String token) async {}

  @override
  Future<AppUser> updateProfile(AppUser user) async {
    activeUser = user;
    return user;
  }

  @override
  Future<void> deleteAccount(String userId, {String? currentPassword}) async {
    activeUser = null;
  }

  @override
  Future<void> logout() async {
    activeUser = null;
  }

  @override
  Future<List<AppUser>> getAllUsers() async =>
      activeUser == null ? [] : [activeUser!];
}

class _FakeRestApi extends RestApiDatasource {
  _FakeRestApi({required this.internetAvailable});

  bool internetAvailable;

  @override
  Future<bool> hasInternetAccess() async => internetAvailable;

  @override
  Future<Map<String, dynamic>?> checkHealth() async => null;
}

class _FakeCatalogRepo implements CatalogRepository {
  List<Product> store = List<Product>.from(Product.initialCatalog);
  final Set<int> favs = {};
  final Map<int, int> cart = {};

  @override
  Future<void> clearCart() async => cart.clear();

  @override
  Future<void> deleteProduct(int id) async =>
      store.removeWhere((p) => p.id == id);

  @override
  Future<Map<int, int>> getCartQuantities() async => Map<int, int>.from(cart);

  @override
  Future<Set<int>> getFavorites() async => Set<int>.from(favs);

  @override
  Future<List<Product>> getProducts() async => List<Product>.from(store);

  @override
  Future<void> saveProduct(Product product) async {
    final idx = store.indexWhere((p) => p.id == product.id);
    if (idx == -1) {
      store.add(product);
    } else {
      store[idx] = product;
    }
  }

  @override
  Future<void> setCartQuantity(int productId, int quantity) async {
    if (quantity <= 0) {
      cart.remove(productId);
    } else {
      cart[productId] = quantity;
    }
  }

  @override
  Future<void> setFavorite(int productId, bool isFavorite) async {
    if (isFavorite) {
      favs.add(productId);
    } else {
      favs.remove(productId);
    }
  }
}

class _FakeOrderRepo implements OrderRepository {
  final List<Order> orders = [];
  final List<PushNotificationItem> notifs = [];

  @override
  Future<Order> createOrder(Order order) async {
    orders.add(order);
    notifs.add(
      PushNotificationItem(
        id: 'n_${orders.length}',
        userId: order.userId,
        title: 'Pedido ${order.id} confirmado',
        body: 'Recibimos tu orden.',
        orderId: order.id,
        orderStatus: order.status,
        source: 'HTMLStore',
        isRead: false,
        receivedAt: DateTime.now(),
      ),
    );
    return order;
  }

  @override
  Future<void> deleteNotification(String id, {String? userId}) async {
    notifs.removeWhere((n) => n.id == id);
  }

  @override
  Future<void> restoreNotification(PushNotificationItem item) async {
    notifs.add(item);
  }

  @override
  Future<PushNotificationItem> dispatchCustomPush({
    required String userId,
    required String title,
    required String body,
    String orderId = '',
    String orderStatus = '',
  }) async {
    final n = PushNotificationItem(
      id: 'n_custom',
      userId: userId,
      title: title,
      body: body,
      orderId: orderId,
      orderStatus: orderStatus,
      source: 'HTMLStore',
      isRead: false,
      receivedAt: DateTime.now(),
    );
    notifs.add(n);
    return n;
  }

  @override
  Future<List<PushNotificationItem>> getNotifications({AppUser? user}) async =>
      user == null
          ? notifs
          : notifs
              .where((n) => n.userId == user.id || n.userId == 'all')
              .toList();

  @override
  Stream<List<PushNotificationItem>> watchNotifications(AppUser? user) =>
      const Stream.empty();

  @override
  Future<List<Order>> getOrders({AppUser? user}) async => orders;

  @override
  Stream<List<Order>> watchOrders(AppUser? user) => const Stream.empty();

  @override
  Future<void> markAllNotificationsRead({String? userId}) async {}

  @override
  Future<void> markNotificationRead(String id, {String? userId}) async {
    final idx = notifs.indexWhere((n) => n.id == id);
    if (idx != -1) {
      notifs[idx] = notifs[idx].copyWith(isRead: true);
    }
  }

  @override
  Future<Order> updateOrderStatus({
    required Order order,
    required String nextStatus,
  }) async {
    final updated = order.copyWith(status: nextStatus, updatedAt: DateTime.now());
    final idx = orders.indexWhere((o) => o.id == order.id);
    if (idx != -1) orders[idx] = updated;
    return updated;
  }
}

void main() {
  test('PasswordHasher genera salt y verifica hashes SHA-256 correctamente', () {
    final salt = PasswordHasher.generateSalt();
    final hash = PasswordHasher.hashPassword('Admin#2026', salt);

    expect(PasswordHasher.verifyPassword('Admin#2026', salt, hash), isTrue);
    expect(PasswordHasher.verifyPassword('Incorrecta', salt, hash), isFalse);
  });

  test('StoreViewModel y CartViewModel controlan stock máximo y calculan IVA 15%', () async {
    final repo = _FakeCatalogRepo();
    final storeVm = StoreViewModel(catalogRepository: repo);
    final cartVm = CartViewModel(catalogRepository: repo);

    await Future.wait([storeVm.loadStore(), cartVm.loadCart()]);

    final item = storeVm.products.firstWhere((p) => p.id == 10); // stock 3, 65.10
    expect(await cartVm.addProduct(item), isTrue);
    expect(await cartVm.addProduct(item), isTrue);
    expect(await cartVm.addProduct(item), isTrue);
    expect(await cartVm.addProduct(item), isFalse); // excede stock 3

    expect(cartVm.itemCount, 3);
    expect(cartVm.subtotalFor(storeVm.products), closeTo(195.3, 0.01));
    expect(
      cartVm.ivaFor(storeVm.products),
      closeTo(195.3 * AppConstants.ivaRate, 0.01),
    );
    expect(cartVm.totalFor(storeVm.products), closeTo(195.3 * 1.15, 0.01));

    storeVm.selectCategoryTab('Consolas');
    expect(
      storeVm.filteredProducts.every((p) => p.category == 'Consola'),
      isTrue,
    );
  });

  test('PlaceOrderUseCase y UpdateOrderStatusUseCase validan rol admin y flujo de pedido', () async {
    final catalogRepo = _FakeCatalogRepo();
    final orderRepo = _FakeOrderRepo();
    final placeOrder = PlaceOrderUseCase(
      orderRepository: orderRepo,
      catalogRepository: catalogRepo,
    );
    final updateStatus = UpdateOrderStatusUseCase(orderRepository: orderRepo);

    final customer = AppUser(
      id: 'u1',
      name: 'Cliente',
      email: 'c@test.ec',
      phone: '099',
      address: 'ESPE',
      role: 'customer',
      createdAt: DateTime.now(),
    );
    final admin = customer.copyWith(role: 'admin');

    final order = await placeOrder.execute(
      user: customer,
      products: catalogRepo.store,
      cartQuantities: {1: 2},
      ivaRate: AppConstants.ivaRate,
      deliveryMode: 'Retiro en tienda',
    );

    expect(order.status, 'Registrado');
    expect(order.subtotal, closeTo(950.0, 0.01));
    expect(order.iva, closeTo(142.5, 0.01));
    expect(order.total, closeTo(1092.5, 0.01));
    expect(catalogRepo.store.firstWhere((p) => p.id == 1).stock, 8);

    expect(
      () => updateStatus.execute(
        actor: customer,
        order: order,
        nextStatus: 'En preparación',
      ),
      throwsA(isA<AuthException>()),
    );

    final updated = await updateStatus.execute(
      actor: admin,
      order: order,
      nextStatus: 'Listo',
    );
    expect(updated.status, 'Listo');
  });

  test('ThemeViewModel persiste y restaura ThemeMode', () async {
    SharedPreferences.setMockInitialValues({});
    final vm1 = ThemeViewModel();
    await vm1.loadThemeMode();
    expect(vm1.themeMode, ThemeMode.system);

    await vm1.setThemeMode(ThemeMode.dark);
    expect(vm1.themeMode, ThemeMode.dark);

    final vm2 = ThemeViewModel();
    await vm2.loadThemeMode();
    expect(vm2.themeMode, ThemeMode.dark);
  });

  test('AppRoutes valida argumentos obligatorios en /product-detail', () {
    expect(
      () => AppRoutes.onGenerateRoute(
        const RouteSettings(name: ProductDetailView.routeName),
      ),
      throwsArgumentError,
    );
  });

  testWidgets('ProductCard alterna favoritos al doble toque y abre menú contextual', (tester) async {
    var fav = false;
    var shared = false;
    var edited = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 220,
            height: 380,
            child: StatefulBuilder(
              builder: (context, setState) => ProductCard(
                product: Product.initialCatalog.first,
                isFavorite: fav,
                isAdmin: true,
                onTapDetail: () {},
                onToggleFavorite: () => setState(() => fav = !fav),
                onAddToCart: () {},
                onShare: () => shared = true,
                onAdminEdit: () => edited = true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('product-card-1')));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byKey(const ValueKey('product-card-1')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Editar producto'), findsOneWidget);
    await tester.tap(find.text('Compartir producto'));
    await tester.pumpAndSettle();
    expect(shared, isTrue);
    expect(edited, isFalse);
  });

  test('OrderViewModel verifica internet real sin depender de 10.0.2.2', () async {
    final catalogRepo = _FakeCatalogRepo();
    final orderRepo = _FakeOrderRepo();
    final restApi = _FakeRestApi(internetAvailable: true);
    final vm = OrderViewModel(
      orderRepository: orderRepo,
      placeOrderUseCase: PlaceOrderUseCase(
        orderRepository: orderRepo,
        catalogRepository: catalogRepo,
      ),
      updateOrderStatusUseCase: UpdateOrderStatusUseCase(
        orderRepository: orderRepo,
      ),
      restApi: restApi,
      hardwareService: HardwareBridgeService(),
      pdfInvoiceService: PdfInvoiceService(),
    );

    expect(await vm.checkConnectivity(), isTrue);
    expect(vm.isConnected, isTrue);

    restApi.internetAvailable = false;
    expect(await vm.checkConnectivity(), isFalse);
    expect(vm.isConnected, isFalse);

    const fail = NativeActionResult(ok: false, errorMessage: 'Error PDF');
    expect(fail.ok, isFalse);
    expect(fail.errorMessage, 'Error PDF');
  });

  test('NotificationViewModel elimina, restaura y marca como leída correctamente', () async {
    final orderRepo = _FakeOrderRepo();
    await orderRepo.dispatchCustomPush(
      userId: 'u_demo',
      title: 'Pedido actualizado',
      body: 'Tu pedido está en preparación',
      orderId: 'ORD-1',
      orderStatus: 'En preparación',
    );
    final vm = NotificationViewModel(orderRepository: orderRepo);
    await vm.refresh();

    expect(vm.notifications.length, 1);
    expect(vm.unreadCount, 1);

    await vm.markRead(vm.notifications.first.id);
    expect(vm.unreadCount, 0);

    final removed = await vm.deleteNotification(vm.notifications.first.id);
    expect(removed, isNotNull);
    expect(vm.notifications, isEmpty);

    await vm.restoreNotification(removed!);
    expect(vm.notifications.length, 1);
  });

  test('ThemeViewModel persiste hapticsEnabled y sincroniza HapticHelper', () async {
    SharedPreferences.setMockInitialValues({});
    final vm = ThemeViewModel();
    await vm.loadThemeMode();
    expect(vm.hapticsEnabled, isTrue);
    expect(HapticHelper.enabled, isTrue);

    await vm.setHapticsEnabled(false);
    expect(vm.hapticsEnabled, isFalse);
    expect(HapticHelper.enabled, isFalse);
  });

  test('PdfInvoiceService genera factura con tildes WinAnsi y versión 1.2.4+4', () {
    expect(AppConstants.appVersion, '1.2.4+4');
    final user = AppUser(
      id: 'u1',
      name: 'César Galarza',
      email: 'cesar@htmlstore.ec',
      phone: '0999999999',
      address: 'Av. Shirys y Nación',
      role: 'customer',
      createdAt: DateTime(2026, 12, 10),
    );
    final order = Order(
      id: 'ORD-2026',
      userId: 'u1',
      userName: user.name,
      items: const [
        OrderItem(
          productId: 1,
          productName: 'Edición Pokémon Escarlata',
          unitPrice: 60.0,
          quantity: 1,
        ),
      ],
      subtotal: 60.0,
      iva: 9.0,
      total: 69.0,
      status: 'Registrado',
      deliveryMode: 'Envío a domicilio',
      createdAt: DateTime(2026, 12, 10, 11, 20),
      updatedAt: DateTime(2026, 12, 10, 11, 20),
    );

    final bytes = PdfInvoiceService.buildFallbackBrandedPdfBytes(
      order: order,
      user: user,
      createdAtLabel: '10/12/2026 11:20',
    );
    final decoded = latin1.decode(bytes);
    expect(decoded.startsWith('%PDF-1.4'), isTrue);
    expect(decoded.contains('/WinAnsiEncoding'), isTrue);
    expect(decoded.contains('César Galarza'), isTrue);
    expect(decoded.contains('Edición Pokémon Escarlata'), isTrue);
    expect(decoded.contains('Envío a domicilio'), isTrue);
  });

  testWidgets('SettingsView edita perfil y teléfono sin errores de dependents al cerrar modal', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final authRepo = _FakeAuthRepo()
      ..activeUser = AppUser(
        id: 'u_google',
        name: 'Diver César',
        email: 'diver.cesar123@gmail.com',
        phone: '',
        address: 'Grupo Febres Cordero, Sangolquí',
        role: 'customer',
        authProvider: 'google.com',
        createdAt: DateTime(2026, 12, 10),
      );

    final fcm = _FakeFcmService();
    final hardware = _FakeHardwareService();
    final themeVm = ThemeViewModel();
    final authVm = AuthViewModel(
      authRepository: authRepo,
      hardwareService: hardware,
      biometricService: BiometricService(),
      locationService: LocationService(),
      fcmService: fcm,
    );
    await authVm.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<FcmService>.value(value: fcm),
          Provider<HardwareBridgeService>.value(value: hardware),
          ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
          ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const SettingsView(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Editar perfil y foto'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(
      find.widgetWithText(TextField, 'Teléfono'),
      '0995572799',
    );
    await tester.tap(find.text('Guardar cambios'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(authVm.currentUser?.phone, '0995572799');
    expect(find.text('Perfil y dirección actualizados.'), findsOneWidget);
  });
}
