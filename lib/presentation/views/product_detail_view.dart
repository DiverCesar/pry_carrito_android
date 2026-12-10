import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../domain/entities/product.dart';
import '../viewmodels/catalog_viewmodel.dart';
import '../widgets/cyber_hud_frame.dart';
import '../widgets/product_image_view.dart';
import 'cart_view.dart';

class ProductDetailView extends StatefulWidget {
  const ProductDetailView({super.key, required this.product});

  static const routeName = '/detail';

  final Product product;

  @override
  State<ProductDetailView> createState() => _ProductDetailViewState();
}

class _ProductDetailViewState extends State<ProductDetailView> {
  late final PageController _imageController;
  String _selectedVariant = 'Original';

  @override
  void initState() {
    super.initState();
    _imageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = context.read<CatalogViewModel>();
      if (vm.selectedProduct?.id != widget.product.id) {
        vm.selectProduct(widget.product);
      }
    });
  }

  @override
  void dispose() {
    _imageController.dispose();
    super.dispose();
  }

  void _animateToImage(int index) {
    final len = widget.product.galleryImages.length;
    if (index < 0 || index >= len) return;
    _imageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CatalogViewModel>();
    final product = vm.selectedProduct?.id == widget.product.id
        ? vm.selectedProduct!
        : widget.product;
    final images = product.galleryImages;
    final imageIndex = vm.currentImageIndex;
    final isFav = vm.isFavorite(product);

    return Scaffold(
      appBar: AppBar(
        title: const Text('FICHA DEL ARTÍCULO'),
        actions: [
          IconButton(
            tooltip: isFav ? 'Quitar de favoritos' : 'Agregar a favoritos',
            onPressed: () => vm.toggleFavorite(product),
            icon: Icon(
              isFav ? Icons.favorite : Icons.favorite_border,
              color: AppColors.accentPink,
            ),
          ),
          PopupMenuButton<String>(
            color: AppColors.surfaceElevated,
            onSelected: (choice) {
              if (choice == 'sku') {
                Clipboard.setData(ClipboardData(text: product.sku));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('SKU ${product.sku} copiado')),
                );
              } else if (choice == 'cart') {
                Navigator.of(context).pushNamed(CartView.routeName);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'sku', child: Text('Copiar SKU')),
              PopupMenuItem(value: 'cart', child: Text('Ir al carrito')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            CyberHudFrame(
              accentColor: AppColors.accentBlue,
              padding: EdgeInsets.zero,
              child: SizedBox(
                height: 290,
                child: Stack(
                  children: [
                    // Gesto 2 (Tarea 2.2): Deslizamiento horizontal entre imágenes
                    PageView.builder(
                      key: ValueKey('product-image-gallery-${product.id}'),
                      controller: _imageController,
                      itemCount: images.length,
                      onPageChanged: vm.setCurrentImageIndex,
                      itemBuilder: (context, index) => Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(14),
                        child: index == 0
                            ? Hero(
                                tag: 'product-hero-${product.id}',
                                child: ProductImageView(
                                  image: images[index],
                                  fit: BoxFit.contain,
                                ),
                              )
                            : ProductImageView(
                                image: images[index],
                                fit: BoxFit.contain,
                              ),
                      ),
                    ),
                    if (images.length > 1)
                      Positioned(
                        left: 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _GalleryArrow(
                            icon: Icons.chevron_left,
                            onPressed: () => _animateToImage(imageIndex - 1),
                          ),
                        ),
                      ),
                    if (images.length > 1)
                      Positioned(
                        right: 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: _GalleryArrow(
                            icon: Icons.chevron_right,
                            onPressed: () => _animateToImage(imageIndex + 1),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                images.length,
                (index) => GestureDetector(
                  onTap: () => _animateToImage(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: imageIndex == index ? 24 : 8,
                    height: 5,
                    color: imageIndex == index
                        ? AppColors.accentPink
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text(
                'Desliza horizontalmente para explorar la galería',
                style: TextStyle(color: AppColors.textMuted, fontSize: 11.5),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                CyberTag(label: product.category.toUpperCase(), color: AppColors.accentBlue),
                const SizedBox(width: 8),
                CyberTag(label: product.sku, color: AppColors.accentYellow),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              product.name,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '\$${product.price.toStringAsFixed(2)} USD',
                  style: const TextStyle(
                    color: AppColors.accentPink,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  product.stock > 0
                      ? '${product.stock} disponibles'
                      : 'Agotado',
                  style: TextStyle(
                    color: product.stock > 0
                        ? AppColors.successGreen
                        : AppColors.dangerRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              product.description,
              style: const TextStyle(color: Color(0xFFD6D1E2), height: 1.5),
            ),
            const SizedBox(height: 20),
            CyberHudFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'VARIANTE DE EDICIÓN',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      fontSize: 12.5,
                      color: AppColors.accentBlue,
                    ),
                  ),
                  const SizedBox(height: 4),
                  RadioGroup<String>(
                    groupValue: _selectedVariant,
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedVariant = v);
                    },
                    child: Column(
                      children: ['Original', 'Edición Cyber Rosa', 'Edición Obsidian']
                          .map(
                            (variant) => RadioListTile<String>(
                              value: variant,
                              activeColor: AppColors.accentPink,
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: Text(variant),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: product.stock > 0
                        ? () async {
                            final added = await vm.addToCart(product);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    added
                                        ? '${product.name} ($_selectedVariant) agregado.'
                                        : 'No hay más stock disponible.',
                                  ),
                                ),
                              );
                          }
                        : null,
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('Agregar al carrito'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GalleryArrow extends StatelessWidget {
  const _GalleryArrow({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primaryDark.withValues(alpha: 0.72),
      shape: const BeveledRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: Colors.white),
        ),
      ),
    );
  }
}
