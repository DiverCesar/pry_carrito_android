import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/hardware_bridge_service.dart';
import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/product.dart';
import '../../viewmodels/cart_viewmodel.dart';
import '../../viewmodels/store_viewmodel.dart';
import '../../widgets/metallic_sheen_overlay.dart';
import '../../widgets/product_image_view.dart';
import '../cart/cart_view.dart';

class ProductDetailView extends StatefulWidget {
  const ProductDetailView({super.key, required this.product});

  static const String routeName = '/product-detail';

  final Product product;

  @override
  State<ProductDetailView> createState() => _ProductDetailViewState();
}

class _ProductDetailViewState extends State<ProductDetailView> {
  final PageController _pageController = PageController();
  int _quantity = 1;
  String _selectedEdition = 'Estándar';

  static const List<String> _editions = [
    'Estándar',
    'Empaque de regalo',
  ];

  void _openImageZoom(BuildContext context, List<dynamic> images, int initialIndex) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (zoomCtx) => Scaffold(
          appBar: AppBar(title: Text(widget.product.name)),
          body: InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ProductImageView(
                  image: widget.product.galleryImages[initialIndex],
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final storeVm = context.watch<StoreViewModel>();
    final cartVm = context.watch<CartViewModel>();

    final liveProduct = storeVm.products.firstWhere(
      (p) => p.id == widget.product.id,
      orElse: () => widget.product,
    );
    final images = liveProduct.galleryImages;
    final isFavorite = storeVm.isFavorite(liveProduct);
    final hasStock = liveProduct.stock > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(liveProduct.category),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: isFavorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
            onPressed: () => storeVm.toggleFavorite(liveProduct),
            icon: Icon(
              isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: isFavorite ? colors.brandWine : null,
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Compartir producto',
            onPressed: () async {
              await context.read<HardwareBridgeService>().shareText(
                    subject: liveProduct.name,
                    text:
                        '${liveProduct.name} - \$${liveProduct.price.toStringAsFixed(2)} en HTMLStore',
                  );
            },
            icon: const Icon(Icons.share_outlined),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Ver carrito',
            onPressed: () => Navigator.of(context).pushNamed(CartView.routeName),
            icon: Badge.count(
              count: cartVm.itemCount,
              isLabelVisible: cartVm.itemCount > 0,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1.15,
              child: MetallicSheenOverlay(
                active: storeVm.currentImageIndex == 0,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surface,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: images.length,
                    onPageChanged: storeVm.setCurrentImageIndex,
                    itemBuilder: (context, index) {
                      final view = GestureDetector(
                        onTap: () => _openImageZoom(context, images, index),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: ProductImageView(
                            image: images[index],
                            fit: BoxFit.contain,
                          ),
                        ),
                      );
                      if (index == 0) {
                        return Hero(
                          tag: 'product-hero-${liveProduct.id}',
                          child: view,
                        );
                      }
                      return view;
                    },
                  ),
                ),
              ),
            ),
            if (images.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(images.length, (i) {
                    final active = i == storeVm.currentImageIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      width: active ? 20 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? colors.brandWine : colors.hairline,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    );
                  }),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: colors.elevatedSurface,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: colors.hairline),
                        ),
                        child: Text(
                          liveProduct.sku,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: (hasStock ? colors.success : colors.danger)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          hasStock
                              ? '${liveProduct.stock} disponibles'
                              : 'Agotado',
                          style: textTheme.labelMedium?.copyWith(
                            color: hasStock ? colors.success : colors.danger,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    liveProduct.name,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '\$${liveProduct.price.toStringAsFixed(2)}',
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.brandWine,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Descripción',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    liveProduct.description,
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'Presentación',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: RadioGroup<String>(
                      groupValue: _selectedEdition,
                      onChanged: (value) {
                        if (value == null) return;
                        HapticFeedback.selectionClick();
                        setState(() => _selectedEdition = value);
                      },
                      child: Column(
                        children: _editions
                            .map(
                              (edition) => RadioListTile<String>(
                                value: edition,
                                title: Text(edition),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: colors.cardSurface,
            border: Border(top: BorderSide(color: colors.hairline)),
          ),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: colors.elevatedSurface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: colors.hairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      tooltip: 'Disminuir cantidad',
                      onPressed: _quantity > 1
                          ? () {
                              HapticFeedback.selectionClick();
                              setState(() => _quantity--);
                            }
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      child: Text(
                        '$_quantity',
                        style: textTheme.titleMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      tooltip: 'Aumentar cantidad',
                      onPressed: hasStock && _quantity < liveProduct.stock
                          ? () {
                              HapticFeedback.selectionClick();
                              setState(() => _quantity++);
                            }
                          : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton.icon(
                  onPressed: hasStock
                      ? () async {
                          final added = await cartVm.addProduct(
                            liveProduct,
                            amount: _quantity,
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  added
                                      ? '$_quantity x ${liveProduct.name} ($_selectedEdition) al carrito'
                                      : 'Stock insuficiente para la cantidad solicitada',
                                ),
                              ),
                            );
                        }
                      : null,
                  icon: const Icon(Icons.add_shopping_cart_rounded),
                  label: Text(hasStock ? 'Agregar al carrito' : 'Agotado'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
