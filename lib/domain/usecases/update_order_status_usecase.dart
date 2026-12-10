import '../entities/app_user.dart';
import '../entities/order.dart';
import '../../core/errors/app_exception.dart';
import '../repositories/order_repository.dart';

class UpdateOrderStatusUseCase {
  UpdateOrderStatusUseCase({required this.orderRepository});

  final OrderRepository orderRepository;

  static const validStatuses = [
    'Registrado',
    'En preparación',
    'Listo',
    'Entregado',
  ];

  Future<Order> execute({
    required AppUser actor,
    required Order order,
    required String nextStatus,
  }) async {
    if (!actor.isAdmin) {
      throw const AuthException(
        'Acceso denegado: solo un administrador autorizado puede actualizar pedidos.',
      );
    }
    if (!validStatuses.contains(nextStatus)) {
      throw ValidationException('Estado inválido: $nextStatus');
    }
    return orderRepository.updateOrderStatus(
      order: order,
      nextStatus: nextStatus,
    );
  }
}
