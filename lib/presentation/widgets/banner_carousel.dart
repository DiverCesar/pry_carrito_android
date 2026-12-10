import 'package:flutter/material.dart';

import '../../core/theme/htmlstore_colors.dart';

class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key});

  static const bannerKey = ValueKey('home-banner-carousel');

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
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    _controller.animateToPage(
      page.clamp(0, BannerCarousel._banners.length - 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = (constraints.maxWidth / 2.35).clamp(150.0, 240.0);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: colors.hairline),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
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
                      itemBuilder: (context, index) => Image.asset(
                        BannerCarousel._banners[index],
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => ColoredBox(
                          color: colors.cardSurface,
                          child: Center(
                            child: Icon(
                              Icons.videogame_asset_rounded,
                              size: 48,
                              color: colors.brandWine,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                              width: _currentPage == index ? 20 : 8,
                              height: 6,
                              decoration: BoxDecoration(
                                color: _currentPage == index
                                    ? colors.brandWine
                                    : Colors.white.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(AppRadius.pill),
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
          ),
        );
      },
    );
  }
}
