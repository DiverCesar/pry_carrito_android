import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/fcm_service.dart';
import '../../../core/services/haptic_helper.dart';
import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/push_notification_item.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/notification_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';
import '../../viewmodels/store_viewmodel.dart';
import '../../widgets/notification_banner.dart';
import '../notifications/notifications_view.dart';
import '../orders/orders_view.dart';
import '../profile/profile_view.dart';
import '../store/store_view.dart';

class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  static const String routeName = '/home';

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  int _selectedIndex = 0;
  String? _highlightedOrderId;
  PushNotificationItem? _activeBanner;
  StreamSubscription<PushNotificationItem>? _fcmSub;
  Timer? _bannerTimer;
  DateTime? _lastBackPressAt;

  @override
  void initState() {
    super.initState();
    final fcm = context.read<FcmService>();
    _fcmSub = fcm.foregroundNotifications.listen(_onForegroundPush);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthViewModel>().currentUser;
      context.read<OrderViewModel>().bindToUser(user);
      context.read<NotificationViewModel>().bindToUser(user);
    });
  }

  Future<void> _onForegroundPush(PushNotificationItem item) async {
    if (!mounted) return;
    await Future.wait([
      context.read<NotificationViewModel>().refresh(),
      context.read<OrderViewModel>().refreshOrders(),
    ]);
    if (!mounted) return;
    _bannerTimer?.cancel();
    setState(() => _activeBanner = item);
    _bannerTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) {
        setState(() => _activeBanner = null);
      }
    });
  }

  void _openOrderFromNotification(String orderId) {
    _bannerTimer?.cancel();
    setState(() {
      _activeBanner = null;
      _highlightedOrderId = orderId;
      _selectedIndex = 1;
    });
  }

  void _handleBackNavigation(bool didPop) {
    if (didPop) return;
    if (_selectedIndex != 0) {
      HapticHelper.selection();
      setState(() {
        _selectedIndex = 0;
        _lastBackPressAt = null;
      });
      unawaited(
        Future.wait([
          context.read<StoreViewModel>().loadStore(),
          context.read<OrderViewModel>().checkConnectivity(),
        ]),
      );
      return;
    }

    final now = DateTime.now();
    final last = _lastBackPressAt;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }

    _lastBackPressAt = now;
    unawaited(context.read<StoreViewModel>().loadStore());
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('Presiona atrás de nuevo para salir'),
        ),
      );
  }

  @override
  void dispose() {
    _fcmSub?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationViewModel>().unreadCount;
    final colors = context.storeColors;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final pages = [
      const StoreView(),
      OrdersView(highlightedOrderId: _highlightedOrderId),
      NotificationsView(onOpenOrder: _openOrderFromNotification),
      ProfileView(
        onOpenOrders: () => setState(() {
          _selectedIndex = 1;
          _lastBackPressAt = null;
        }),
        onOpenFavorites: () {
          context.read<StoreViewModel>().setFavoritesOnly(true);
          setState(() {
            _selectedIndex = 0;
            _lastBackPressAt = null;
          });
        },
      ),
    ];

    final content = Stack(
      children: [
        IndexedStack(
          index: _selectedIndex,
          children: pages,
        ),
        if (_activeBanner != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + AppSpacing.sm,
            left: 0,
            right: 0,
            child: NotificationBanner(
              item: _activeBanner!,
              onDismiss: () {
                _bannerTimer?.cancel();
                setState(() => _activeBanner = null);
              },
              onTap: () {
                final item = _activeBanner!;
                context.read<NotificationViewModel>().markRead(item.id);
                _openOrderFromNotification(item.orderId);
              },
            ),
          ),
      ],
    );

    final scaffold = isWide
        ? Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) => setState(() {
                    _selectedIndex = i;
                    _lastBackPressAt = null;
                  }),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.storefront_outlined),
                      selectedIcon: Icon(Icons.storefront_rounded),
                      label: Text('Tienda'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long_rounded),
                      label: Text('Pedidos'),
                    ),
                    NavigationRailDestination(
                      icon: Badge.count(
                        count: unread,
                        isLabelVisible: unread > 0,
                        child: const Icon(Icons.notifications_outlined),
                      ),
                      selectedIcon: Badge.count(
                        count: unread,
                        isLabelVisible: unread > 0,
                        child: const Icon(Icons.notifications_rounded),
                      ),
                      label: const Text('Avisos'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: Text('Perfil'),
                    ),
                  ],
                ),
                VerticalDivider(width: 1, color: colors.hairline),
                Expanded(child: content),
              ],
            ),
          )
        : Scaffold(
            body: content,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() {
                _selectedIndex = i;
                _lastBackPressAt = null;
              }),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.storefront_outlined),
                  selectedIcon: Icon(Icons.storefront_rounded),
                  label: 'Tienda',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long_rounded),
                  label: 'Pedidos',
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: unread,
                    isLabelVisible: unread > 0,
                    child: const Icon(Icons.notifications_outlined),
                  ),
                  selectedIcon: Badge.count(
                    count: unread,
                    isLabelVisible: unread > 0,
                    child: const Icon(Icons.notifications_rounded),
                  ),
                  label: 'Avisos',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Perfil',
                ),
              ],
            ),
          );

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _handleBackNavigation(didPop),
      child: scaffold,
    );
  }
}
