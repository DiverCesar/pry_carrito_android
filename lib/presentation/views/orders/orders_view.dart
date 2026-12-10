import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/app_user.dart';
import '../../../domain/entities/order.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/notification_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';

enum _OrderMenuAction {
  openPdf,
  sharePdf,
  statusPreparing,
  statusReady,
  statusDelivered,
}

class OrdersView extends StatelessWidget {
  const OrdersView({super.key, this.highlightedOrderId});

  static const String routeName = '/orders';

  final String? highlightedOrderId;

  Future<void> _handleAction(
    BuildContext context,
    _OrderMenuAction action,
    Order order,
    AppUser actor,
  ) async {
    final orderVm = context.read<OrderViewModel>();
    final notifVm = context.read<NotificationViewModel>();

    switch (action) {
      case _OrderMenuAction.openPdf:
        final res = await orderVm.openInvoice(order: order, user: actor);
        if (!res.ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                res.errorMessage ??
                    'No se encontró una aplicación para abrir PDF.',
              ),
            ),
          );
        }
      case _OrderMenuAction.sharePdf:
        final res = await orderVm.shareInvoice(order: order, user: actor);
        if (!res.ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                res.errorMessage ?? 'No se pudo compartir el comprobante PDF.',
              ),
            ),
          );
        }
      case _OrderMenuAction.statusPreparing:
        await orderVm.advanceOrderStatus(
          actor: actor,
          order: order,
          nextStatus: 'En preparación',
        );
        await notifVm.refresh(user: actor);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pedido marcado en preparación.')),
          );
        }
      case _OrderMenuAction.statusReady:
        await orderVm.advanceOrderStatus(
          actor: actor,
          order: order,
          nextStatus: 'Listo',
        );
        await notifVm.refresh(user: actor);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pedido marcado como listo.')),
          );
        }
      case _OrderMenuAction.statusDelivered:
        await orderVm.advanceOrderStatus(
          actor: actor,
          order: order,
          nextStatus: 'Entregado',
        );
        await notifVm.refresh(user: actor);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pedido marcado como entregado.')),
          );
        }
    }
  }

  List<PopupMenuEntry<_OrderMenuAction>> _buildMenuItems(
    BuildContext context,
    Order order,
    bool isAdmin,
  ) {
    final colors = context.storeColors;
    return [
      PopupMenuItem(
        value: _OrderMenuAction.openPdf,
        child: Row(
          children: [
            Icon(Icons.picture_as_pdf_outlined, size: 18, color: colors.brandWine),
            const SizedBox(width: AppSpacing.sm),
            const Flexible(
              child: Text('Ver comprobante PDF', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: _OrderMenuAction.sharePdf,
        child: Row(
          children: [
            Icon(Icons.share_outlined, size: 18, color: colors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            const Flexible(
              child: Text('Compartir comprobante', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      if (isAdmin && order.status != 'Entregado') const PopupMenuDivider(),
      if (isAdmin && order.status == 'Registrado')
        const PopupMenuItem(
          value: _OrderMenuAction.statusPreparing,
          child: Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 18),
              SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text('Marcar en preparación', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      if (isAdmin &&
          (order.status == 'Registrado' || order.status == 'En preparación'))
        const PopupMenuItem(
          value: _OrderMenuAction.statusReady,
          child: Row(
            children: [
              Icon(Icons.local_shipping_outlined, size: 18),
              SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text('Marcar como listo', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      if (isAdmin && order.status != 'Entregado')
        PopupMenuItem(
          value: _OrderMenuAction.statusDelivered,
          child: Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, size: 18, color: colors.success),
              const SizedBox(width: AppSpacing.sm),
              const Flexible(
                child: Text('Marcar como entregado', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
    ];
  }

  void _showLongPressMenu(
    BuildContext context,
    Offset globalPosition,
    Order order,
    AppUser actor,
  ) {
    HapticFeedback.mediumImpact();
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
      Offset.zero & overlay.size,
    );
    showMenu<_OrderMenuAction>(
      context: context,
      position: position,
      items: _buildMenuItems(context, order, actor.isAdmin),
    ).then((selected) {
      if (selected != null && context.mounted) {
        _handleAction(context, selected, order, actor);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final actor = authVm.currentUser;
    final orders = orderVm.ordersForUser(actor);

    return Scaffold(
      appBar: AppBar(
        title: Text(authVm.isAdmin ? 'Pedidos de tienda' : 'Mis pedidos'),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Actualizar pedidos',
            onPressed: orderVm.refreshOrders,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: actor == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 56,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Inicia sesión para consultar tus pedidos',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Ve a la pestaña Perfil para acceder a tu cuenta.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : orders.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.local_mall_outlined,
                          size: 56,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Aún no tienes pedidos',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Tus compras aparecerán aquí con seguimiento en tiempo real.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: orderVm.refreshOrders,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      final isHighlighted = order.id == highlightedOrderId;
                      final stepIndex = AppConstants.orderStatuses
                          .indexOf(order.status)
                          .clamp(0, AppConstants.orderStatuses.length - 1);
                      final dateLabel = DateFormat('dd/MM/yyyy HH:mm')
                          .format(order.createdAt.toLocal());

                      return GestureDetector(
                        onLongPressStart: (d) => _showLongPressMenu(
                          context,
                          d.globalPosition,
                          order,
                          actor,
                        ),
                        child: Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            side: BorderSide(
                              color: isHighlighted
                                  ? colors.brandWine
                                  : colors.hairline,
                              width: isHighlighted ? 1.5 : 1,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            order.id,
                                            style: textTheme.titleMedium?.copyWith(
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            authVm.isAdmin
                                                ? '${order.userName} · $dateLabel'
                                                : dateLabel,
                                            style: textTheme.bodySmall?.copyWith(
                                              color: colors.textSecondary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.md,
                                        vertical: AppSpacing.xs,
                                      ),
                                      decoration: BoxDecoration(
                                        color: (order.status == 'Entregado'
                                                ? colors.success
                                                : colors.brandWine)
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Text(
                                        order.status,
                                        style: textTheme.labelMedium?.copyWith(
                                          color: order.status == 'Entregado'
                                              ? colors.success
                                              : colors.brandWine,
                                        ),
                                      ),
                                    ),
                                    PopupMenuButton<_OrderMenuAction>(
                                      tooltip: 'Opciones del pedido',
                                      onSelected: (action) => _handleAction(
                                        context,
                                        action,
                                        order,
                                        actor,
                                      ),
                                      itemBuilder: (ctx) => _buildMenuItems(
                                        ctx,
                                        order,
                                        authVm.isAdmin,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  children: List.generate(
                                    AppConstants.orderStatuses.length,
                                    (i) {
                                      final reached = i <= stepIndex;
                                      return Expanded(
                                        child: Container(
                                          margin: EdgeInsets.only(
                                            right: i <
                                                    AppConstants
                                                            .orderStatuses
                                                            .length -
                                                        1
                                                ? AppSpacing.xs
                                                : 0,
                                          ),
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: reached
                                                ? colors.brandWine
                                                : colors.hairline,
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                ...order.items.map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.xs,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${item.quantity} x ${item.productName}',
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodyMedium,
                                          ),
                                        ),
                                        Text(
                                          '\$${(item.unitPrice * item.quantity).toStringAsFixed(2)}',
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: colors.textSecondary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Divider(height: AppSpacing.xl),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      order.deliveryMode,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      'Total \$${order.total.toStringAsFixed(2)}',
                                      style: textTheme.titleMedium?.copyWith(
                                        color: colors.brandWine,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
