import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import '../widgets/cyber_hud_frame.dart';

class NotificationsView extends StatelessWidget {
  const NotificationsView({super.key});

  @override
  Widget build(BuildContext context) {
    final orderVm = context.watch<OrderViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final items = orderVm.notifications;

    return Scaffold(
      appBar: AppBar(
        title: const Text('CENTRO DE ALERTAS PUSH'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Marcar todas como leídas',
              onPressed: orderVm.markAllRead,
              icon: const Icon(Icons.done_all, color: AppColors.accentBlue),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: CyberHudFrame(
              accentColor: orderVm.restServerOnline
                  ? AppColors.successGreen
                  : AppColors.accentYellow,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    orderVm.restServerOnline ? Icons.cloud_done : Icons.cloud_off,
                    color: orderVm.restServerOnline
                        ? AppColors.successGreen
                        : AppColors.accentYellow,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          orderVm.restServerOnline
                              ? 'API REST + Push Dispatcher CONECTADO'
                              : 'Modo Local SQLite (REST Fallback activo)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          orderVm.apiBaseUrl,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => orderVm.sendTestPush(
                      userId: authVm.currentUser?.id ?? 'all',
                    ),
                    child: const Text('Test Push', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: CyberHudFrame(
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none,
                              size: 52,
                              color: AppColors.textMuted,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Sin notificaciones recibidas aún.\nRealiza una compra o pulsa "Test Push".',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textMuted),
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
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final n = items[index];
                        return InkWell(
                          onTap: () => orderVm.markNotificationRead(n.id),
                          child: CyberHudFrame(
                            accentColor: n.isRead ? null : AppColors.accentPink,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(top: 3),
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: n.isRead
                                        ? AppColors.borderColor
                                        : AppColors.accentPink,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              n.title,
                                              style: TextStyle(
                                                fontWeight: n.isRead
                                                    ? FontWeight.w600
                                                    : FontWeight.w900,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          if (n.orderStatus.isNotEmpty)
                                            CyberTag(
                                              label: n.orderStatus.toUpperCase(),
                                              color: AppColors.accentBlue,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        n.body,
                                        style: const TextStyle(
                                          color: Color(0xFFD6D1E2),
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            n.source,
                                            style: const TextStyle(
                                              color: AppColors.accentYellow,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            DateFormat('dd/MM · HH:mm:ss')
                                                .format(n.receivedAt),
                                            style: const TextStyle(
                                              color: AppColors.textMuted,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
