import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/hardware_bridge_service.dart';
import '../../domain/entities/product.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/catalog_viewmodel.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/cyber_hud_frame.dart';
import '../widgets/product_card.dart';
import 'cart_view.dart';
import 'product_detail_view.dart';

class ProductsView extends StatefulWidget {
  const ProductsView({super.key});

  static const routeName = '/products';

  @override
  State<ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<ProductsView> {
  final _searchController = TextEditingController();
  StreamSubscription<SensorTelemetry>? _shakeSub;
  DateTime _lastShakeTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _favoritesOnly = false;
  String _selectedCategory = 'Todos';
  int _logoTapCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hw = context.read<HardwareBridgeService>();
      _shakeSub = hw.sensorStream().listen((telemetry) {
        if (!mounted || !telemetry.isShake) return;
        final now = DateTime.now();
        if (now.difference(_lastShakeTime).inSeconds < 5) return;
        _lastShakeTime = now;
        _showShakeDealModal();
      });
    });
  }

  @override
  void dispose() {
    _shakeSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _showShakeDealModal() {
    final catalogVm = context.read<CatalogViewModel>();
    final featured = catalogVm.products.where((p) => p.stock > 0).toList();
    if (featured.isEmpty) return;
    final pick = featured[DateTime.now().millisecond % featured.length];
    context.read<HardwareBridgeService>().vibrate('success');

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.vibration, color: AppColors.accentYellow),
            SizedBox(width: 8),
            Expanded(child: Text('Shake Deal Desbloqueado')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                pick.galleryPaths.first,
                height: 110,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(Icons.videogame_asset, size: 64),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              pick.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              '\$${pick.price.toStringAsFixed(2)} USD · Stock: ${pick.stock}',
              style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              catalogVm.selectProduct(pick);
              Navigator.of(context).pushNamed(ProductDetailView.routeName, arguments: pick);
            },
            child: const Text('Inspeccionar'),
          ),
        ],
      ),
    );
  }

  void _handleLogoTap() {
    _logoTapCount += 1;
    if (_logoTapCount >= 3) {
      _logoTapCount = 0;
      _showGaboEasterEgg();
    }
  }

  void _showGaboEasterEgg() {
    context.read<HardwareBridgeService>().vibrate('success');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modo Secreto · Gabo Edition'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'lib/assets/img/gabo_easter_egg.png',
              height: 160,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 12),
            const Text(
              'Easter Egg clásico migrado de Pry_Carrito_Semi.\n'
              'De HTML en 3er semestre a Clean Architecture + Hardware Android.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('GG WP'),
          ),
        ],
      ),
    );
  }

  void _showHardwareDiagnosticsSheet() {
    final specs = context.read<AuthViewModel>().hardwareSpecs;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.memory, color: AppColors.accentBlue),
                SizedBox(width: 8),
                Text(
                  'TELEMETRÍA DE HARDWARE NATIVO',
                  style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.8),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SpecRow(label: 'Dispositivo', value: specs.deviceModel),
            _SpecRow(label: 'Android API', value: 'SDK ${specs.sdkInt}'),
            _SpecRow(label: 'Giroscopio (Parallax HUD)', value: specs.hasGyroscope ? 'ACTIVO' : 'NO'),
            _SpecRow(label: 'Acelerómetro (Shake Deal)', value: specs.hasAccelerometer ? 'ACTIVO' : 'NO'),
            _SpecRow(label: 'Cámara (Avatar / Catálogo)', value: specs.hasCamera ? 'ACTIVA' : 'NO'),
            _SpecRow(label: 'Biometría / PIN Seguro', value: specs.canAuthenticateBiometrics ? 'LISTA' : 'NO CONFIG.'),
            _SpecRow(label: 'Motor Háptico', value: specs.hasVibrator ? 'ACTIVO' : 'NO'),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalogVm = context.watch<CatalogViewModel>();
    final hardwareService = context.read<HardwareBridgeService>();
    final query = _searchController.text.trim().toLowerCase();

    final filtered = catalogVm.products.where((p) {
      final matchesQuery = p.name.toLowerCase().contains(query) ||
          p.sku.toLowerCase().contains(query);
      final matchesCat =
          _selectedCategory == 'Todos' || p.category == _selectedCategory;
      final matchesFav = !_favoritesOnly || catalogVm.isFavorite(p);
      return matchesQuery && matchesCat && matchesFav;
    }).toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: GestureDetector(
          onTap: _handleLogoTap,
          onLongPress: _showGaboEasterEgg,
          child: Row(
            children: [
              Image.asset('lib/assets/img/logo.png', width: 30, height: 30),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HTMLSTORE',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.3,
                    ),
                  ),
                  Text(
                    'CYBER GAMING · ECUADOR',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: AppColors.accentBlue,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Hardware del dispositivo',
            onPressed: _showHardwareDiagnosticsSheet,
            icon: const Icon(Icons.sensors, color: AppColors.accentBlue),
          ),
          IconButton(
            tooltip: _favoritesOnly ? 'Mostrar todos' : 'Solo favoritos',
            onPressed: () => setState(() => _favoritesOnly = !_favoritesOnly),
            icon: Icon(
              _favoritesOnly ? Icons.favorite : Icons.favorite_border,
              color: AppColors.accentPink,
            ),
          ),
          IconButton(
            tooltip: 'Abrir carrito',
            onPressed: () => Navigator.of(context).pushNamed(CartView.routeName),
            icon: Badge(
              isLabelVisible: catalogVm.cartItemCount > 0,
              label: Text('${catalogVm.cartItemCount}'),
              backgroundColor: AppColors.accentPink,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.accentBlue,
        onRefresh: catalogVm.loadCatalog,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Buscar consolas, mandos, Pokémon o SKU...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.close, size: 18),
                              )
                            : null,
                      ),
                    ),
                  ),
                  BannerCarousel(hardwareService: hardwareService),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: AppConstants.categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = AppConstants.categories[index];
                        final selected = _selectedCategory == cat;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategory = cat),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: ShapeDecoration(
                              color: selected
                                  ? AppColors.accentPink
                                  : AppColors.cardBg,
                              shape: BeveledRectangleBorder(
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(10),
                                  bottomLeft: Radius.circular(10),
                                ),
                                side: BorderSide(
                                  color: selected
                                      ? AppColors.accentPink
                                      : AppColors.borderColor,
                                ),
                              ),
                            ),
                            child: Text(
                              cat.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: selected
                                    ? Colors.white
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _favoritesOnly
                                ? 'MIS FAVORITOS'
                                : _selectedCategory == 'Todos'
                                    ? 'CATÁLOGO COMPLETO'
                                    : _selectedCategory.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        CyberTag(
                          label: '${filtered.length} ÍTEMS',
                          color: AppColors.accentBlue,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: CyberHudFrame(
                      accentColor: AppColors.accentPink,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videogame_asset_off_outlined,
                            size: 46,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _favoritesOnly
                                ? 'No tienes favoritos guardados aún.'
                                : 'No se encontraron productos para tu búsqueda.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount =
                        (constraints.crossAxisExtent / 172).floor().clamp(2, 5);
                    final aspectRatio = switch (crossAxisCount) {
                      2 => 0.64,
                      3 => 0.72,
                      _ => 0.78,
                    };
                    return SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: aspectRatio,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final product = filtered[index];
                          return ProductCard(
                            product: product,
                            isFavorite: catalogVm.isFavorite(product),
                            onTapDetail: () => _openDetail(product),
                            onToggleFavorite: () =>
                                catalogVm.toggleFavorite(product),
                            onAddToCart: () => _addProductToCart(product),
                          );
                        },
                        childCount: filtered.length,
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

  void _openDetail(Product product) {
    context.read<CatalogViewModel>().selectProduct(product);
    Navigator.of(context).pushNamed(
      ProductDetailView.routeName,
      arguments: product,
    );
  }

  Future<void> _addProductToCart(Product product) async {
    final added = await context.read<CatalogViewModel>().addToCart(product);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added
                ? '${product.name} agregado al carrito.'
                : 'Stock máximo alcanzado para ${product.name}.',
          ),
        ),
      );
  }
}

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
