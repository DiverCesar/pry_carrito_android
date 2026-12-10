import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/catalog_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import 'main_shell_view.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  static const routeName = '/';

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _scale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final authVm = context.read<AuthViewModel>();
    final catalogVm = context.read<CatalogViewModel>();
    final orderVm = context.read<OrderViewModel>();

    await Future.wait([
      _controller.forward().orCancel.catchError((_) {}),
      authVm.initialize(),
      catalogVm.loadCatalog(),
      orderVm.initialize(),
      Future<void>.delayed(const Duration(milliseconds: 1500)),
    ]);

    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(MainShellView.routeName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: ShapeDecoration(
                        color: AppColors.cardBg,
                        shape: const BeveledRectangleBorder(
                          borderRadius: BorderRadius.only(
                            topRight: Radius.circular(24),
                            bottomLeft: Radius.circular(24),
                          ),
                          side: BorderSide(
                            color: AppColors.accentBlue,
                            width: 1.4,
                          ),
                        ),
                      ),
                      child: Image.asset(
                        'lib/assets/img/logo.png',
                        width: 132,
                        height: 132,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'HTMLSTORE',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'GAMING HARDWARE & COLLECTIBLES · EC',
                      style: TextStyle(
                        color: AppColors.accentBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const SizedBox(
                      width: 120,
                      child: LinearProgressIndicator(
                        color: AppColors.accentPink,
                        backgroundColor: AppColors.borderColor,
                        minHeight: 3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
