import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import 'admin_view.dart';
import 'auth_view.dart';
import 'notifications_view.dart';
import 'orders_view.dart';
import 'products_view.dart';

class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  static const routeName = '/home';

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final unread = orderVm.unreadNotificationsCount;
    final isAdmin = authVm.isAdmin;

    final tabs = <_ShellTab>[
      const _ShellTab(
        label: 'Tienda',
        icon: Icons.storefront_outlined,
        activeIcon: Icons.storefront,
        view: ProductsView(),
      ),
      const _ShellTab(
        label: 'Pedidos',
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long,
        view: OrdersView(),
      ),
      _ShellTab(
        label: 'Alertas',
        icon: Icons.notifications_outlined,
        activeIcon: Icons.notifications,
        badgeCount: unread,
        view: const NotificationsView(),
      ),
      _ShellTab(
        label: authVm.isLoggedIn ? 'Perfil' : 'Ingresar',
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        avatarPath: authVm.currentUser?.avatarPath,
        view: const AuthView(),
      ),
      if (isAdmin)
        const _ShellTab(
          label: 'Admin',
          icon: Icons.admin_panel_settings_outlined,
          activeIcon: Icons.admin_panel_settings,
          view: AdminView(),
        ),
    ];

    final safeIndex = _selectedIndex.clamp(0, tabs.length - 1);
    if (safeIndex != _selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _selectedIndex = safeIndex);
      });
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final body = IndexedStack(
          index: safeIndex,
          children: tabs.map((t) => t.view).toList(growable: false),
        );

        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  backgroundColor: const Color(0xFF130E26),
                  selectedIndex: safeIndex,
                  onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
                  labelType: NavigationRailLabelType.all,
                  indicatorColor: AppColors.accentPink.withValues(alpha: 0.22),
                  selectedIconTheme: const IconThemeData(color: AppColors.accentBlue),
                  unselectedIconTheme: const IconThemeData(color: AppColors.textMuted),
                  selectedLabelTextStyle: const TextStyle(
                    color: AppColors.accentBlue,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                  unselectedLabelTextStyle: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                  destinations: tabs
                      .map(
                        (t) => NavigationRailDestination(
                          icon: _TabIcon(tab: t, active: false),
                          selectedIcon: _TabIcon(tab: t, active: true),
                          label: Text(t.label),
                        ),
                      )
                      .toList(),
                ),
                const VerticalDivider(width: 1, color: AppColors.borderColor),
                Expanded(child: body),
              ],
            ),
          );
        }

        return Scaffold(
          body: body,
          bottomNavigationBar: _CyberBottomDock(
            tabs: tabs,
            selectedIndex: safeIndex,
            onSelect: (idx) => setState(() => _selectedIndex = idx),
          ),
        );
      },
    );
  }
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.view,
    this.badgeCount = 0,
    this.avatarPath,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget view;
  final int badgeCount;
  final String? avatarPath;
}

class _TabIcon extends StatelessWidget {
  const _TabIcon({required this.tab, required this.active});

  final _ShellTab tab;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final avatar = tab.avatarPath;
    Widget baseIcon;
    if (avatar != null && File(avatar).existsSync()) {
      baseIcon = Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? AppColors.accentBlue : AppColors.textMuted,
            width: active ? 1.8 : 1.0,
          ),
          image: DecorationImage(
            image: FileImage(File(avatar)),
            fit: BoxFit.cover,
          ),
        ),
      );
    } else {
      baseIcon = Icon(
        active ? tab.activeIcon : tab.icon,
        size: 22,
        color: active ? AppColors.accentBlue : AppColors.textMuted,
      );
    }

    if (tab.badgeCount > 0) {
      return Badge(
        label: Text('${tab.badgeCount}'),
        backgroundColor: AppColors.accentPink,
        textColor: Colors.white,
        child: baseIcon,
      );
    }
    return baseIcon;
  }
}

class _CyberBottomDock extends StatelessWidget {
  const _CyberBottomDock({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<_ShellTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF120D24),
        border: Border(top: BorderSide(color: AppColors.borderColor, width: 1.2)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: List.generate(tabs.length, (index) {
              final tab = tabs[index];
              final active = index == selectedIndex;
              return Expanded(
                child: InkWell(
                  onTap: () => onSelect(index),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        top: 0,
                        left: 14,
                        right: 14,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          height: 3,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.accentBlue
                                : Colors.transparent,
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color: AppColors.accentBlue.withValues(alpha: 0.6),
                                      blurRadius: 8,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _TabIcon(tab: tab, active: active),
                          const SizedBox(height: 4),
                          Text(
                            tab.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  active ? FontWeight.w800 : FontWeight.w500,
                              letterSpacing: 0.3,
                              color: active
                                  ? AppColors.accentBlue
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
