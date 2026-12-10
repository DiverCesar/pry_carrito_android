import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/hardware_bridge_service.dart';
import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/product.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/cart_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';
import '../../viewmodels/store_viewmodel.dart';
import '../../widgets/banner_carousel.dart';
import '../../widgets/product_card.dart';
import '../../widgets/product_form_sheet.dart';
import '../cart/cart_view.dart';
import '../product_detail/product_detail_view.dart';

class StoreView extends StatefulWidget {
  const StoreView({super.key});

  static const String routeName = '/store';

  @override
  State<StoreView> createState() => _StoreViewState();
}

class _StoreViewState extends State<StoreView> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleAddToCart(
    BuildContext context,
    CartViewModel cartVm,
    Product product,
  ) async {
    final added = await cartVm.addProduct(product);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added
                ? '${product.name} agregado al carrito'
                : 'Stock insuficiente para ${product.name}',
          ),
        ),
      );
  }

  Future<void> _handleShare(BuildContext context, Product product) async {
    final hardware = context.read<HardwareBridgeService>();
    final ok = await hardware.shareText(
      subject: product.name,
      text: '${product.name} - \$${product.price.toStringAsFixed(2)} en HTMLStore',
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el menú de compartir.')),
      );
    }
  }

  Future<void> _showStockDialog(
    BuildContext context,
    StoreViewModel storeVm,
    Product product,
  ) async {
    final nextStock = await showDialog<int>(
      context: context,
      builder: (_) => _StockEditDialog(product: product),
    );
    if (nextStock == null || !context.mounted) return;
    await storeVm.updateProductStock(product, nextStock);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stock de ${product.name} actualizado a $nextStock.'),
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    StoreViewModel storeVm,
    Product product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text('¿Deseas eliminar "${product.name}" del catálogo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await storeVm.deleteProduct(product.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${product.name} eliminado del catálogo.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final storeVm = context.watch<StoreViewModel>();
    final cartVm = context.watch<CartViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final products = storeVm.filteredProducts;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'lib/assets/img/logo.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: AppSpacing.sm),
            const Text('HTMLStore'),
          ],
        ),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Favoritos',
            onPressed: storeVm.toggleFavoritesFilter,
            icon: Icon(
              storeVm.favoritesOnly
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: storeVm.favoritesOnly ? colors.brandWine : null,
            ),
          ),
          if (authVm.isAdmin)
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: 'Nuevo producto',
              onPressed: () => ProductFormSheet.show(context),
              icon: const Icon(Icons.add_box_outlined),
            ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Carrito de compras',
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
      body: RefreshIndicator(
        onRefresh: () => Future.wait([
          storeVm.loadStore(),
          orderVm.checkConnectivity(),
        ]),
        child: CustomScrollView(
          slivers: [
            if (!orderVm.isConnected)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: colors.elevatedSurface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: colors.hairline),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 18,
                          color: colors.warning,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Sin conexión',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: storeVm.setSearchQuery,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar consolas, accesorios, celulares...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: storeVm.searchQuery.isNotEmpty
                        ? IconButton(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            tooltip: 'Limpiar búsqueda',
                            onPressed: () {
                              _searchCtrl.clear();
                              storeVm.setSearchQuery('');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: BannerCarousel(),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 64,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: AppConstants.categoryTabs.length,
                  separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final tab = AppConstants.categoryTabs[index];
                    final selected = storeVm.selectedCategoryTab == tab;
                    return ChoiceChip(
                      label: Text(tab),
                      selected: selected,
                      onSelected: (_) => storeVm.selectCategoryTab(tab),
                    );
                  },
                ),
              ),
            ),
            if (storeVm.isLoading && products.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (products.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 48,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'No encontramos productos con esos filtros.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyLarge?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          storeVm.setSearchQuery('');
                          storeVm.selectCategoryTab('Todos');
                          if (storeVm.favoritesOnly) {
                            storeVm.toggleFavoritesFilter();
                          }
                        },
                        child: const Text('Limpiar filtros'),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.crossAxisExtent;
                    final crossAxisCount = width >= 900
                        ? 4
                        : width >= 600
                            ? 3
                            : 2;
                    const spacing = AppSpacing.md;
                    final colWidth =
                        (width - (spacing * (crossAxisCount - 1))) /
                            crossAxisCount;
                    final extent = (colWidth / 1.05) + 176;

                    return SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final product = products[index];
                          return ProductCard(
                            product: product,
                            isFavorite: storeVm.isFavorite(product),
                            isAdmin: authVm.isAdmin,
                            onTapDetail: () {
                              storeVm.selectProduct(product);
                              Navigator.of(context).pushNamed(
                                ProductDetailView.routeName,
                                arguments: product,
                              );
                            },
                            onToggleFavorite: () => storeVm.toggleFavorite(product),
                            onAddToCart: () =>
                                _handleAddToCart(context, cartVm, product),
                            onShare: () => _handleShare(context, product),
                            onAdminEdit: authVm.isAdmin
                                ? () => ProductFormSheet.show(
                                      context,
                                      existing: product,
                                    )
                                : null,
                            onAdminUpdateStock: authVm.isAdmin
                                ? () => _showStockDialog(
                                      context,
                                      storeVm,
                                      product,
                                    )
                                : null,
                            onAdminDelete: authVm.isAdmin
                                ? () => _confirmDelete(
                                      context,
                                      storeVm,
                                      product,
                                    )
                                : null,
                          );
                        },
                        childCount: products.length,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: spacing,
                        mainAxisSpacing: spacing,
                        mainAxisExtent: extent,
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StockEditDialog extends StatefulWidget {
  const _StockEditDialog({required this.product});

  final Product product;

  @override
  State<_StockEditDialog> createState() => _StockEditDialogState();
}

class _StockEditDialogState extends State<_StockEditDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.product.stock}');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Actualizar stock'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.product.name),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Unidades disponibles',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = int.tryParse(_ctrl.text.trim());
            if (parsed != null && parsed >= 0) {
              Navigator.of(context).pop(parsed);
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
