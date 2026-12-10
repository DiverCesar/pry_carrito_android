import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/htmlstore_colors.dart';
import '../../../routes/app_routes.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/cart_viewmodel.dart';
import '../../viewmodels/notification_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';
import '../../viewmodels/store_viewmodel.dart';
import '../../viewmodels/theme_viewmodel.dart';
import '../../widgets/metallic_sheen_overlay.dart';
import '../shell/main_shell_view.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  static const String routeName = '/';

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrap();
    });
  }

  Future<void> _bootstrap() async {
    final themeVm = context.read<ThemeViewModel>();
    final authVm = context.read<AuthViewModel>();
    final storeVm = context.read<StoreViewModel>();
    final cartVm = context.read<CartViewModel>();
    final orderVm = context.read<OrderViewModel>();
    final notifVm = context.read<NotificationViewModel>();

    await Future.wait([
      themeVm.loadThemeMode(),
      authVm.initialize(),
      storeVm.loadStore(),
      cartVm.loadCart(),
      orderVm.initialize(),
      notifVm.refresh(),
      Future<void>.delayed(const Duration(milliseconds: 1350)),
    ]);

    if (!mounted || _navigated) return;
    _navigated = true;

    Navigator.of(context).pushReplacement(
      AppRoutes.fadeTo(const MainShellView()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      backgroundColor: bgColor,
      body: Center(
        child: SizedBox(
          width: 128,
          height: 128,
          child: MetallicSheenOverlay(
            continuous: true,
            duration: const Duration(milliseconds: 1400),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Image.asset(
                'lib/assets/img/logo.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
