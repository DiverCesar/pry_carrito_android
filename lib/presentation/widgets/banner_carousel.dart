import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/hardware_bridge_service.dart';

class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key, required this.hardwareService});

  static const bannerKey = ValueKey('home-banner-carousel');
  final HardwareBridgeService hardwareService;

  static const _banners = [
    'lib/assets/img/banners/banner_1.png',
    'lib/assets/img/banners/banner_2.png',
    'lib/assets/img/banners/banner_3.png',
  ];

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  late final PageController _controller;
  StreamSubscription<SensorTelemetry>? _sensorSub;
  int _currentPage = 0;
  double _parallaxX = 0.0;
  double _parallaxY = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _sensorSub = widget.hardwareService.sensorStream().listen((telemetry) {
      if (!mounted || !telemetry.available) return;
      final targetX = (telemetry.gy * 5.0).clamp(-10.0, 10.0);
      final targetY = (telemetry.gx * 3.5).clamp(-6.0, 6.0);
      if ((targetX - _parallaxX).abs() > 0.3 ||
          (targetY - _parallaxY).abs() > 0.3) {
        setState(() {
          _parallaxX = targetX;
          _parallaxY = targetY;
        });
      }
    });
  }

  @override
  void dispose() {
    _sensorSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    _controller.animateToPage(
      page.clamp(0, BannerCarousel._banners.length - 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = (constraints.maxWidth / 2.35).clamp(155.0, 260.0);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: AppColors.cardBg,
            shape: const BeveledRectangleBorder(
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                topLeft: Radius.circular(4),
                bottomRight: Radius.circular(4),
              ),
              side: BorderSide(color: AppColors.borderColor, width: 1.2),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: height,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  PageView.builder(
                    key: BannerCarousel.bannerKey,
                    controller: _controller,
                    itemCount: BannerCarousel._banners.length,
                    onPageChanged: (index) => setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        transform: Matrix4.translationValues(_parallaxX, _parallaxY, 0),
                        child: Transform.scale(
                          scale: 1.04,
                          child: Image.asset(
                            BannerCarousel._banners[index],
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppColors.cardBg,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.videogame_asset,
                                size: 52,
                                color: AppColors.accentBlue,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primaryDark.withValues(alpha: 0.78),
                        border: Border.all(
                          color: AppColors.accentBlue.withValues(alpha: 0.65),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sensors, size: 12, color: AppColors.accentBlue),
                          SizedBox(width: 4),
                          Text(
                            'HUD PARALLAX',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: AppColors.accentBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _CarouselNavButton(
                        icon: Icons.chevron_left,
                        tooltip: 'Banner anterior',
                        onPressed: () => _goToPage(_currentPage - 1),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _CarouselNavButton(
                        icon: Icons.chevron_right,
                        tooltip: 'Banner siguiente',
                        onPressed: () => _goToPage(_currentPage + 1),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        BannerCarousel._banners.length,
                        (index) => GestureDetector(
                          onTap: () => _goToPage(index),
                          child: AnimatedContainer(
                            key: ValueKey(
                              _currentPage == index
                                  ? 'active-banner-dot'
                                  : 'banner-dot-$index',
                            ),
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _currentPage == index ? 26 : 10,
                            height: 4,
                            decoration: BoxDecoration(
                              color: _currentPage == index
                                  ? AppColors.accentBlue
                                  : Colors.white.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CarouselNavButton extends StatelessWidget {
  const _CarouselNavButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primaryDark.withValues(alpha: 0.65),
      shape: const BeveledRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
        side: BorderSide(color: AppColors.borderColor),
      ),
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}
