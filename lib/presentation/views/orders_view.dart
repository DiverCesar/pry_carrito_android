import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/order.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import '../widgets/cyber_hud_frame.dart';

class OrdersView extends StatelessWidget {
  const OrdersView({super.key});

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final user = authVm.currentUser;
    final orders = orderVm.ordersForUser(user);

    return Scaffold(
      appBar: AppBar(
        title: const Text('MIS PEDIDOS'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: orderVm.refreshOrdersAndNotifications,
            icon: const Icon(Icons.refresh, color: AppColors.accentBlue),
          ),
        ],
      ),
      body: user == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: CyberHudFrame(
                  accentColor: AppColors.accentBlue,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_person_outlined, size: 52, color: AppColors.accentBlue),
                      SizedBox(height: 12),
                      Text(
                        'Inicia sesión en la pestaña Perfil / Ingresar para consultar tu historial de pedidos y facturas PDF.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : orders.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: CyberHudFrame(
                      accentColor: AppColors.accentPink,
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 52, color: AppColors.textMuted),
                          SizedBox(height: 10),
                          Text(
                            'Aún no has realizado pedidos.',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: AppColors.accentBlue,
                  onRefresh: orderVm.refreshOrdersAndNotifications,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _OrderCard(order: order);
                    },
                  ),
                ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Order order;

  Color _statusColor(String status) {
    switch (status) {
      case 'Registrado':
        return AppColors.accentBlue;
      case 'En preparación':
        return AppColors.accentYellow;
      case 'Listo':
        return AppColors.accentPink;
      case 'Entregado':
        return AppColors.successGreen;
      default:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authVm = context.read<AuthViewModel>();
    final orderVm = context.read<OrderViewModel>();
    final statusColor = _statusColor(order.status);
    final stepIdx = AppConstants.orderStatuses.indexOf(order.status).clamp(0, 3);

    return CyberHudFrame(
      accentColor: statusColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.id,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      DateFormat('dd/MM/yyyy · HH:mm').format(order.createdAt),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              CyberTag(label: order.status.toUpperCase(), color: statusColor),
              PopupMenuButton<String>(
                color: AppColors.surfaceElevated,
                onSelected: (action) async {
                  final user = authVm.currentUser;
                  if (user == null) return;
                  if (action == 'pdf') {
                    final opened = await orderVm.openInvoice(order: order, user: user);
                    if (!opened && context.mounted) {
                      await orderVm.shareInvoice(order: order, user: user);
                    }
                  } else if (action == 'share') {
                    await orderVm.shareInvoice(order: order, user: user);
                  } else if (action == 'copy') {
                    await Clipboard.setData(ClipboardData(text: order.id));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Código ${order.id} copiado')),
                      );
                    }
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'pdf', child: Text('Abrir Factura PDF')),
                  PopupMenuItem(value: 'share', child: Text('Compartir Factura')),
                  PopupMenuItem(value: 'copy', child: Text('Copiar ID de orden')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Timeline de estados (Informe 2.1)
          Row(
            children: List.generate(AppConstants.orderStatuses.length, (i) {
              final reached = i <= stepIdx;
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      color: reached ? statusColor : AppColors.borderColor,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppConstants.orderStatuses[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: reached ? FontWeight.w800 : FontWeight.w500,
                        color: reached ? statusColor : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          ...order.items.map(
            (it) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${it.quantity}x ${it.productName}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
                    ),
                  ),
                  Text(
                    '\$${(it.unitPrice * it.quantity).toStringAsFixed(2)}',
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const Divider(color: AppColors.borderColor, height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                order.deliveryMode,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              Text(
                'Total \$${order.total.toStringAsFixed(2)} USD',
                style: const TextStyle(
                  color: AppColors.accentYellow,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
