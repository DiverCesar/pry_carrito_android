import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../domain/entities/product.dart';
import 'product_image_view.dart';

enum ProductContextAction {
  detail,
  favorite,
  addToCart,
  copySku,
}

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.isFavorite,
    required this.onTapDetail,
    required this.onToggleFavorite,
    required this.onAddToCart,
  });

  final Product product;
  final bool isFavorite;
  final VoidCallback onTapDetail;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToCart;

  void _handleContextAction(BuildContext context, ProductContextAction action) {
    switch (action) {
      case ProductContextAction.detail:
        onTapDetail();
      case ProductContextAction.favorite:
        onToggleFavorite();
      case ProductContextAction.addToCart:
        onAddToCart();
      case ProductContextAction.copySku:
        Clipboard.setData(ClipboardData(text: product.sku));
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('SKU ${product.sku} copiado al portapapeles')),
          );
    }
  }

  Future<void> _showContextMenuAt(BuildContext context, Offset globalPos) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<ProductContextAction>(
      context: context,
      color: AppColors.surfaceElevated,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPos.dx, globalPos.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: _buildMenuItems(),
    );
    if (selected != null && context.mounted) {
      _handleContextAction(context, selected);
    }
  }

  List<PopupMenuEntry<ProductContextAction>> _buildMenuItems() {
    return [
      const PopupMenuItem(
        value: ProductContextAction.detail,
        child: Row(
          children: [
            Icon(Icons.visibility_outlined, size: 18, color: AppColors.accentBlue),
            SizedBox(width: 10),
            Text('Ver ficha técnica'),
          ],
        ),
      ),
      PopupMenuItem(
        value: ProductContextAction.favorite,
        child: Row(
          children: [
            Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              size: 18,
              color: AppColors.accentPink,
            ),
            const SizedBox(width: 10),
            Text(isFavorite ? 'Quitar de favoritos' : 'Agregar a favoritos'),
          ],
        ),
      ),
      if (product.stock > 0)
        const PopupMenuItem(
          value: ProductContextAction.addToCart,
          child: Row(
            children: [
              Icon(Icons.add_shopping_cart, size: 18, color: AppColors.accentYellow),
              SizedBox(width: 10),
              Text('Agregar al carrito'),
            ],
          ),
        ),
      const PopupMenuItem(
        value: ProductContextAction.copySku,
        child: Row(
          children: [
            Icon(Icons.qr_code_2, size: 18, color: AppColors.textMuted),
            SizedBox(width: 10),
            Text('Copiar código SKU'),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final hasStock = product.stock > 0;
    return Material(
      key: ValueKey('product-card-${product.id}'),
      color: AppColors.cardBg,
      shape: BeveledRectangleBorder(
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(14),
          bottomLeft: Radius.circular(14),
          topLeft: Radius.circular(4),
          bottomRight: Radius.circular(4),
        ),
        side: BorderSide(
          color: product.featured
              ? AppColors.accentBlue.withValues(alpha: 0.45)
              : AppColors.borderColor,
          width: 1.1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: GestureDetector(
        onLongPressStart: (details) =>
            _showContextMenuAt(context, details.globalPosition),
        child: InkWell(
          onTap: onTapDetail,
          // Gesto 1 (Tarea 2.2): Doble toque alterna favoritos con Provider
          onDoubleTap: onToggleFavorite,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(10),
                      child: Hero(
                        tag: 'product-hero-${product.id}',
                        child: ProductImageView(
                          image: product.galleryImages.first,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        color: AppColors.primaryDark.withValues(alpha: 0.85),
                        child: Text(
                          product.category.toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.accentBlue,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MiniIconSurface(
                            icon: isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: AppColors.accentPink,
                            tooltip: isFavorite
                                ? 'Quitar de favoritos'
                                : 'Agregar a favoritos',
                            onTap: onToggleFavorite,
                          ),
                          const SizedBox(width: 4),
                          PopupMenuButton<ProductContextAction>(
                            tooltip: 'Menú contextual',
                            color: AppColors.surfaceElevated,
                            padding: EdgeInsets.zero,
                            icon: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: AppColors.primaryDark.withValues(alpha: 0.85),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.more_vert,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                            onSelected: (action) =>
                                _handleContextAction(context, action),
                            itemBuilder: (_) => _buildMenuItems(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '\$${product.price.toStringAsFixed(2)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.accentPink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasStock ? 'Stock ${product.stock}' : 'Agotado',
                          style: TextStyle(
                            color: hasStock
                                ? AppColors.accentBlue
                                : AppColors.dangerRed,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: hasStock ? onAddToCart : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            hasStock ? 'Agregar' : 'Sin stock',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniIconSurface extends StatelessWidget {
  const _MiniIconSurface({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}
