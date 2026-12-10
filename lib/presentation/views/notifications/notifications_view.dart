import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/services/haptic_helper.dart';
import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/push_notification_item.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/notification_viewmodel.dart';

enum _NotificationMenuAction {
  openOrder,
  markRead,
  deleteItem,
}

class NotificationsView extends StatelessWidget {
  const NotificationsView({
    super.key,
    required this.onOpenOrder,
  });

  final ValueChanged<String> onOpenOrder;

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Registrado':
        return Icons.receipt_long_rounded;
      case 'En preparación':
        return Icons.inventory_2_rounded;
      case 'Listo':
        return Icons.local_shipping_rounded;
      case 'Entregado':
        return Icons.check_circle_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  String _formatRelativeTime(DateTime dt) {
    final local = dt.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
    return DateFormat('dd/MM HH:mm').format(local);
  }

  Future<void> _deleteWithUndo(
    BuildContext context,
    NotificationViewModel vm,
    PushNotificationItem item,
  ) async {
    await HapticHelper.medium();
    final removed = await vm.deleteNotification(item.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: const Text('Notificación eliminada'),
          action: removed == null
              ? null
              : SnackBarAction(
                  label: 'Deshacer',
                  onPressed: () => vm.restoreNotification(removed),
                ),
        ),
      );
  }

  Future<void> _handleAction(
    BuildContext context,
    _NotificationMenuAction action,
    PushNotificationItem item,
  ) async {
    final vm = context.read<NotificationViewModel>();
    switch (action) {
      case _NotificationMenuAction.openOrder:
        if (!item.isRead) {
          await vm.markRead(item.id);
        }
        if (item.orderId.isNotEmpty) {
          onOpenOrder(item.orderId);
        }
      case _NotificationMenuAction.markRead:
        await vm.markRead(item.id);
      case _NotificationMenuAction.deleteItem:
        await _deleteWithUndo(context, vm, item);
    }
  }

  List<PopupMenuEntry<_NotificationMenuAction>> _buildMenuItems(
    BuildContext context,
    PushNotificationItem item,
  ) {
    final colors = context.storeColors;
    return [
      if (item.orderId.isNotEmpty)
        PopupMenuItem(
          value: _NotificationMenuAction.openOrder,
          child: Row(
            children: [
              Icon(Icons.receipt_long_outlined, size: 18, color: colors.brandWine),
              const SizedBox(width: AppSpacing.sm),
              const Flexible(
                child: Text(
                  'Ver pedido asociado',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      if (!item.isRead)
        const PopupMenuItem(
          value: _NotificationMenuAction.markRead,
          child: Row(
            children: [
              Icon(Icons.done_rounded, size: 18),
              SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  'Marcar como leída',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      PopupMenuItem(
        value: _NotificationMenuAction.deleteItem,
        child: Row(
          children: [
            Icon(Icons.delete_outline_rounded, size: 18, color: colors.danger),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                'Eliminar notificación',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.danger),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  void _showLongPressMenu(
    BuildContext context,
    Offset globalPosition,
    PushNotificationItem item,
  ) {
    HapticHelper.medium();
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final position = RelativeRect.fromRect(
      Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
      Offset.zero & overlay.size,
    );
    showMenu<_NotificationMenuAction>(
      context: context,
      position: position,
      items: _buildMenuItems(context, item),
    ).then((selected) {
      if (selected != null && context.mounted) {
        _handleAction(context, selected, item);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final notifVm = context.watch<NotificationViewModel>();
    final items = notifVm.notifications;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          if (notifVm.unreadCount > 0)
            TextButton(
              onPressed: notifVm.markAllRead,
              child: const Text('Marcar leídas'),
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 56,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Sin notificaciones por ahora',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Te avisaremos cuando cambie el estado de tus pedidos.',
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
              onRefresh: () => notifVm.refresh(user: authVm.currentUser),
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Dismissible(
                    key: ValueKey('notif-dismiss-${item.id}'),
                    background: Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      decoration: BoxDecoration(
                        color: colors.danger,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: Theme.of(context).colorScheme.onError,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            'Eliminar',
                            style: textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onError,
                            ),
                          ),
                        ],
                      ),
                    ),
                    secondaryBackground: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      decoration: BoxDecoration(
                        color: colors.brandWine,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            'Ver pedido',
                            style: textTheme.labelLarge?.copyWith(
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Icon(
                            Icons.receipt_long_rounded,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        ],
                      ),
                    ),
                    confirmDismiss: (direction) async {
                      if (direction == DismissDirection.endToStart) {
                        await HapticHelper.selection();
                        if (!item.isRead) {
                          await notifVm.markRead(item.id);
                        }
                        if (item.orderId.isNotEmpty) {
                          onOpenOrder(item.orderId);
                        }
                        return false;
                      }
                      return true;
                    },
                    onDismissed: (_) => _deleteWithUndo(context, notifVm, item),
                    child: GestureDetector(
                      onLongPressStart: (d) =>
                          _showLongPressMenu(context, d.globalPosition, item),
                      child: Card(
                        color: item.isRead
                            ? colors.cardSurface
                            : colors.elevatedSurface,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          onTap: () => _handleAction(
                            context,
                            _NotificationMenuAction.openOrder,
                            item,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: colors.brandWine
                                        .withValues(alpha: 0.14),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.card),
                                  ),
                                  child: Icon(
                                    _statusIcon(item.orderStatus),
                                    color: colors.brandWine,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          if (!item.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              margin: const EdgeInsets.only(
                                                right: AppSpacing.sm,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colors.brandWine,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              style: textTheme.titleSmall,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        item.body,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        _formatRelativeTime(item.receivedAt),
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
                                PopupMenuButton<_NotificationMenuAction>(
                                  tooltip: 'Opciones de notificación',
                                  onSelected: (action) =>
                                      _handleAction(context, action, item),
                                  itemBuilder: (ctx) =>
                                      _buildMenuItems(ctx, item),
                                ),
                              ],
                            ),
                          ),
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
