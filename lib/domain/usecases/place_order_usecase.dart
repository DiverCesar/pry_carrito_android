import '../entities/app_user.dart';
import '../entities/order.dart';
import '../entities/product.dart';
import '../../core/errors/app_exception.dart';
import '../repositories/catalog_repository.dart';
import '../repositories/order_repository.dart';

class PlaceOrderUseCase {
  PlaceOrderUseCase({
    required this.orderRepository,
    required this.catalogRepository,
  });

  final OrderRepository orderRepository;
  final CatalogRepository catalogRepository;

  Future<Order> execute({
    required AppUser user,
    required List<Product> products,
    required Map<int, int> cartQuantities,
    required double ivaRate,
    required String deliveryMode,
  }) async {
    if (cartQuantities.isEmpty) {
      throw const ValidationException('El carrito está vacío.');
    }

    final items = <OrderItem>[];
    final updatedProducts = <Product>[];
    var subtotal = 0.0;

    for (final entry in cartQuantities.entries) {
      final product = products.firstWhere(
        (p) => p.id == entry.key,
        orElse: () => throw const ValidationException('Producto no encontrado.'),
      );
      if (entry.value <= 0) {
        throw ValidationException('Cantidad inválida para ${product.name}.');
      }
      if (product.stock < entry.value) {
        throw ValidationException('Stock insuficiente para ${product.name}.');
      }
      subtotal += product.price * entry.value;
      items.add(
        OrderItem(
          productId: product.id,
          productName: product.name,
          unitPrice: product.price,
          quantity: entry.value,
        ),
      );
      updatedProducts.add(product.copyWith(stock: product.stock - entry.value));
    }

    final iva = subtotal * ivaRate;
    final total = subtotal + iva;
    final now = DateTime.now();
    final orderId = 'ORD-${now.millisecondsSinceEpoch.toString().substring(7)}';

    final order = Order(
      id: orderId,
      userId: user.id,
      userName: user.name,
      items: items,
      subtotal: subtotal,
      iva: iva,
      total: total,
      status: 'Registrado',
      deliveryMode: deliveryMode,
      createdAt: now,
      updatedAt: now,
    );

    final created = await orderRepository.createOrder(order);
    for (final updated in updatedProducts) {
      await catalogRepository.saveProduct(updated);
    }
    await catalogRepository.clearCart();
    return created;
  }
}
