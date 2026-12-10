import 'package:flutter/material.dart';

import '../../core/services/haptic_helper.dart';
import '../../core/theme/htmlstore_colors.dart';
import '../../domain/entities/product.dart';
import 'metallic_sheen_overlay.dart';
import 'product_image_view.dart';

enum ProductMenuOption {
  addToCart,
  toggleFavorite,
  viewDetails,
  shareProduct,
  adminEdit,
  adminUpdateStock,
  adminDelete,
}

class ProductCard extends StatefulWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.isFavorite,
    required this.isAdmin,
    required this.onTapDetail,
    required this.onToggleFavorite,
    required this.onAddToCart,
    required this.onShare,
    this.onAdminEdit,
    this.onAdminUpdateStock,
    this.onAdminDelete,
  });

  final Product product;
  final bool isFavorite;
  final bool isAdmin;
  final VoidCallback onTapDetail;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToCart;
  final VoidCallback onShare;
  final VoidCallback? onAdminEdit;
  final VoidCallback? onAdminUpdateStock;
  final VoidCallback? onAdminDelete;

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  bool _sheenActive = false;
  double _heartScale = 1.0;

  void _triggerSheen() {
    HapticHelper.selection();
    setState(() => _sheenActive = true);
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _sheenActive = false);
    });
  }

  void _handleDoubleTapFavorite() {
    widget.onToggleFavorite();
    setState(() => _heartScale = 1.28);
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _heartScale = 1.0);
    });
  }

  List<PopupMenuEntry<ProductMenuOption>> _menuItems(BuildContext context) {
    final colors = context.storeColors;
    return [
      if (widget.product.stock > 0)
        PopupMenuItem(
          value: ProductMenuOption.addToCart,
          child: Row(
            children: [
              Icon(Icons.add_shopping_cart_rounded, size: 18, color: colors.brandWine),
              const SizedBox(width: AppSpacing.sm),
              const Flexible(
                child: Text('Agregar al carrito', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      PopupMenuItem(
        value: ProductMenuOption.toggleFavorite,
        child: Row(
          children: [
            Icon(
              widget.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 18,
              color: colors.brandWine,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                widget.isFavorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: ProductMenuOption.viewDetails,
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 18, color: colors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            const Flexible(
              child: Text('Ver detalles', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: ProductMenuOption.shareProduct,
        child: Row(
          children: [
            Icon(Icons.share_rounded, size: 18, color: colors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            const Flexible(
              child: Text('Compartir producto', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      if (widget.isAdmin) ...[
        const PopupMenuDivider(),
        PopupMenuItem(
          value: ProductMenuOption.adminEdit,
          child: Row(
            children: [
              Icon(Icons.edit_rounded, size: 18, color: colors.textPrimary),
              const SizedBox(width: AppSpacing.sm),
              const Flexible(
                child: Text('Editar producto', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: ProductMenuOption.adminUpdateStock,
          child: Row(
            children: [
              Icon(Icons.inventory_2_rounded, size: 18, color: colors.warning),
              const SizedBox(width: AppSpacing.sm),
              const Flexible(
                child: Text('Actualizar stock', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: ProductMenuOption.adminDelete,
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 18, color: colors.danger),
              const SizedBox(width: AppSpacing.sm),
              const Flexible(
                child: Text('Eliminar producto', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  void _handleOption(ProductMenuOption option) {
    switch (option) {
      case ProductMenuOption.addToCart:
        widget.onAddToCart();
      case ProductMenuOption.toggleFavorite:
        widget.onToggleFavorite();
      case ProductMenuOption.viewDetails:
        widget.onTapDetail();
      case ProductMenuOption.shareProduct:
        widget.onShare();
      case ProductMenuOption.adminEdit:
        widget.onAdminEdit?.call();
      case ProductMenuOption.adminUpdateStock:
        widget.onAdminUpdateStock?.call();
      case ProductMenuOption.adminDelete:
        widget.onAdminDelete?.call();
    }
  }

  Future<void> _showLongPressMenu(Offset position) async {
    await HapticHelper.medium();
    if (!mounted) return;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<ProductMenuOption>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: _menuItems(context),
    );
    if (selected != null && mounted) {
      _handleOption(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final product = widget.product;
    final hasStock = product.stock > 0;

    return MouseRegion(
      onEnter: (_) => _triggerSheen(),
      child: MetallicSheenOverlay(
        active: _sheenActive,
        duration: const Duration(milliseconds: 650),
        child: Card(
          key: ValueKey('product-card-${product.id}'),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              GestureDetector(
                onLongPressStart: (details) =>
                    _showLongPressMenu(details.globalPosition),
                child: InkWell(
                  onTapDown: (_) => _triggerSheen(),
                  onTap: widget.onTapDetail,
                  onDoubleTap: _handleDoubleTapFavorite,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(
                        aspectRatio: 1.05,
                        child: ColoredBox(
                          color: Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Hero(
                              tag: 'product-hero-${product.id}',
                              child: ProductImageView(
                                image: product.galleryImages.first,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      '\$${product.price.toStringAsFixed(2)}',
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        color: colors.brandWine,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Text(
                                    hasStock
                                        ? '${product.stock} disp.'
                                        : 'Agotado',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: hasStock
                                          ? colors.textSecondary
                                          : colors.danger,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed:
                                      hasStock ? widget.onAddToCart : null,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      hasStock ? 'Agregar' : 'Sin stock',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      label: widget.isFavorite
                          ? 'Quitar ${product.name} de favoritos'
                          : 'Guardar ${product.name} en favoritos',
                      child: IconButton(
                        onPressed: widget.onToggleFavorite,
                        tooltip: widget.isFavorite
                            ? 'Quitar de favoritos'
                            : 'Guardar en favoritos',
                        icon: Container(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: colors.cardSurface.withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.hairline),
                          ),
                          child: AnimatedScale(
                            scale: _heartScale,
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              widget.isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: colors.brandWine,
                            ),
                          ),
                        ),
                      ),
                    ),
                    PopupMenuButton<ProductMenuOption>(
                      tooltip: 'Opciones de ${product.name}',
                      onSelected: _handleOption,
                      itemBuilder: _menuItems,
                      icon: Container(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: colors.cardSurface.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.hairline),
                        ),
                        child: Icon(
                          Icons.more_vert_rounded,
                          size: 18,
                          color: colors.textPrimary,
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
