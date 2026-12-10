import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pry_carrito_android/core/constants/app_constants.dart';
import 'package:pry_carrito_android/core/errors/app_exception.dart';
import 'package:pry_carrito_android/core/services/hardware_bridge_service.dart';
import 'package:pry_carrito_android/core/utils/password_hasher.dart';
import 'package:pry_carrito_android/domain/entities/app_user.dart';
import 'package:pry_carrito_android/domain/entities/order.dart';
import 'package:pry_carrito_android/domain/entities/product.dart';
import 'package:pry_carrito_android/domain/entities/push_notification_item.dart';
import 'package:pry_carrito_android/domain/repositories/catalog_repository.dart';
import 'package:pry_carrito_android/domain/repositories/order_repository.dart';
import 'package:pry_carrito_android/domain/usecases/place_order_usecase.dart';
import 'package:pry_carrito_android/domain/usecases/update_order_status_usecase.dart';
import 'package:pry_carrito_android/presentation/viewmodels/catalog_viewmodel.dart';
import 'package:pry_carrito_android/presentation/widgets/product_card.dart';
import 'package:pry_carrito_android/routes/app_routes.dart';

class _FakeCatalogRepo implements CatalogRepository {
  List<Product> store = List<Product>.from(Product.initialCatalog);
  final Set<int> favs = {};
  final Map<int, int> cart = {};

  @override
  Future<void> clearCart() async => cart.clear();

  @override
  Future<void> deleteProduct(int id) async => store.removeWhere((p) => p.id == id);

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
        body: 'Registrado',
        orderId: order.id,
        orderStatus: order.status,
        source: 'Test',
        isRead: false,
        receivedAt: DateTime.now(),
      ),
    );
    return order;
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
      source: 'Test',
      isRead: false,
      receivedAt: DateTime.now(),
    );
    notifs.add(n);
    return n;
  }

  @override
  Future<List<PushNotificationItem>> getNotifications() async => notifs;

  @override
  Future<List<Order>> getOrders() async => orders;

  @override
  Future<void> markAllNotificationsRead() async {}

  @override
  Future<void> markNotificationRead(String id) async {}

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

class _NoopHardwareService extends HardwareBridgeService {
  @override
  Future<void> vibrate(String type) async {}
}

void main() {
  test('PasswordHasher genera salt y verifica hashes SHA-256 correctamente', () {
    final salt = PasswordHasher.generateSalt();
    final hash = PasswordHasher.hashPassword('Admin#2026', salt);

    expect(PasswordHasher.verifyPassword('Admin#2026', salt, hash), isTrue);
    expect(PasswordHasher.verifyPassword('Incorrecta', salt, hash), isFalse);
  });

  test('CatalogViewModel controla stock máximo y calcula IVA 15%', () async {
    final repo = _FakeCatalogRepo();
    final vm = CatalogViewModel(
      catalogRepository: repo,
      hardwareService: _NoopHardwareService(),
    );
    await vm.loadCatalog();

    final item = vm.products.firstWhere((p) => p.id == 10); // stock 3, price 65.10
    expect(await vm.addToCart(item), isTrue);
    expect(await vm.addToCart(item), isTrue);
    expect(await vm.addToCart(item), isTrue);
    expect(await vm.addToCart(item), isFalse); // excede stock 3

    expect(vm.cartItemCount, 3);
    expect(vm.cartSubtotal, closeTo(195.3, 0.01));
    expect(vm.cartIva, closeTo(195.3 * AppConstants.ivaRate, 0.01));
    expect(vm.cartTotal, closeTo(195.3 * 1.15, 0.01));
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
      ivaRate: 0.15,
      deliveryMode: 'Retiro en tienda',
    );

    expect(order.status, 'Registrado');
    expect(order.subtotal, closeTo(950.0, 0.01));
    expect(order.iva, closeTo(142.5, 0.01));
    expect(order.total, closeTo(1092.5, 0.01));
    expect(catalogRepo.store.firstWhere((p) => p.id == 1).stock, 8);

    // Un cliente normal NO puede cambiar el estado del pedido
    expect(
      () => updateStatus.execute(
        actor: customer,
        order: order,
        nextStatus: 'En preparación',
      ),
      throwsA(isA<AuthException>()),
    );

    // Un admin sí puede avanzar el estado
    final updated = await updateStatus.execute(
      actor: admin,
      order: order,
      nextStatus: 'Listo',
    );
    expect(updated.status, 'Listo');
  });

  test('AppRoutes valida argumentos obligatorios en /detail', () {
    expect(
      () => AppRoutes.onGenerateRoute(const RouteSettings(name: '/detail')),
      throwsArgumentError,
    );
  });

  testWidgets('ProductCard responde al doble toque alternando favoritos', (tester) async {
    var fav = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 300,
            child: StatefulBuilder(
              builder: (context, setState) => ProductCard(
                product: Product.initialCatalog.first,
                isFavorite: fav,
                onTapDetail: () {},
                onToggleFavorite: () => setState(() => fav = !fav),
                onAddToCart: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('product-card-1')));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byKey(const ValueKey('product-card-1')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });
}
