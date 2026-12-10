import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../domain/entities/product.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/catalog_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import '../widgets/cyber_hud_frame.dart';
import '../widgets/product_image_view.dart';
import 'auth_view.dart';

class CartView extends StatefulWidget {
  const CartView({super.key});

  static const routeName = '/cart';

  @override
  State<CartView> createState() => _CartViewState();
}

class _CartViewState extends State<CartView> {
  String _deliveryMode = 'Retiro en tienda';

  Future<void> _handleCheckout() async {
    final authVm = context.read<AuthViewModel>();
    final catalogVm = context.read<CatalogViewModel>();
    final orderVm = context.read<OrderViewModel>();

    final user = authVm.currentUser;
    if (user == null) {
      final goToLogin = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Inicia sesión para confirmar'),
          content: const Text(
            'Necesitas una cuenta activa para registrar tu pedido, emitir tu factura PDF y recibir alertas push.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Ir a Perfil / Login'),
            ),
          ],
        ),
      );
      if (goToLogin == true && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AuthView(asStandalonePage: true)),
        );
      }
      return;
    }

    if (user.biometricEnabled && authVm.hardwareSpecs.canAuthenticateBiometrics) {
      final verified = await authVm.verifyBiometricChallenge(
        reason: 'Autoriza el pago de \$${catalogVm.cartTotal.toStringAsFixed(2)} USD',
      );
      if (!verified) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Autenticación biométrica cancelada.')),
        );
        return;
      }
      if (!mounted) return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Compra'),
        content: Text(
          'Total con IVA (15%): \$${catalogVm.cartTotal.toStringAsFixed(2)} USD\n'
          'Modalidad: $_deliveryMode',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmar Pedido'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final order = await orderVm.checkout(
        user: user,
        products: catalogVm.products,
        cartQuantities: catalogVm.cartQuantities,
        deliveryMode: _deliveryMode,
      );
      await catalogVm.clearCartLocalState();
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.successGreen),
              SizedBox(width: 8),
              Expanded(child: Text('Pedido Registrado')),
            ],
          ),
          content: Text(
            'Orden ${order.id} creada exitosamente.\n'
            'Se ha enviado una notificación de confirmación y ya puedes descargar tu Factura PDF.',
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () => orderVm.shareInvoice(order: order, user: user),
              icon: const Icon(Icons.picture_as_pdf, size: 18),
              label: const Text('Compartir PDF'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Listo'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al procesar pedido: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogVm = context.watch<CatalogViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final products = catalogVm.cartProducts;

    return Scaffold(
      appBar: AppBar(title: const Text('MI CARRITO')),
      body: products.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: CyberHudFrame(
                  accentColor: AppColors.accentPink,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.shopping_bag_outlined,
                        size: 64,
                        color: AppColors.accentPink,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'TU CARRITO ESTÁ VACÍO',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Explora consolas, controles o cartas Pokémon para añadirlos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Volver a la tienda'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760;
                final itemsList = ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    final qty = catalogVm.cartQuantities[product.id] ?? 1;
                    return Dismissible(
                      key: ValueKey('cart-item-${product.id}'),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => catalogVm.removeProductFromCart(product),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: AppColors.dangerRed.withValues(alpha: 0.25),
                        child: const Icon(Icons.delete_outline, color: AppColors.dangerRed),
                      ),
                      child: _CartItemCard(product: product, quantity: qty),
                    );
                  },
                );

                final summaryPanel = CyberHudFrame(
                  accentColor: AppColors.accentBlue,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'RESUMEN DE FACTURA',
                        style: TextStyle(
                          color: AppColors.accentBlue,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.9,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'Retiro en tienda',
                            label: Text('Retiro', style: TextStyle(fontSize: 12)),
                            icon: Icon(Icons.store, size: 16),
                          ),
                          ButtonSegment(
                            value: 'Envío a domicilio',
                            label: Text('Envío', style: TextStyle(fontSize: 12)),
                            icon: Icon(Icons.local_shipping_outlined, size: 16),
                          ),
                        ],
                        selected: {_deliveryMode},
                        onSelectionChanged: (val) =>
                            setState(() => _deliveryMode = val.first),
                      ),
                      const SizedBox(height: 12),
                      _SummaryRow(
                        label: 'Subtotal (${catalogVm.cartItemCount} ítem/s)',
                        value: '\$${catalogVm.cartSubtotal.toStringAsFixed(2)}',
                      ),
                      _SummaryRow(
                        label: 'IVA (15%)',
                        value: '\$${catalogVm.cartIva.toStringAsFixed(2)}',
                      ),
                      const Divider(color: AppColors.borderColor),
                      _SummaryRow(
                        label: 'TOTAL USD',
                        value: '\$${catalogVm.cartTotal.toStringAsFixed(2)}',
                        highlight: true,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: orderVm.isProcessing ? null : _handleCheckout,
                        icon: orderVm.isProcessing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.lock_outline),
                        label: Text(
                          orderVm.isProcessing
                              ? 'Procesando...'
                              : 'Confirmar y Generar Factura',
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ],
                  ),
                );

                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: itemsList),
                      SizedBox(
                        width: 360,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                          child: summaryPanel,
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    Expanded(child: itemsList),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: summaryPanel,
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final catalogVm = context.read<CatalogViewModel>();

    return CyberHudFrame(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            width: 68,
            height: 68,
            color: Colors.white,
            padding: const EdgeInsets.all(6),
            child: ProductImageView(
              image: product.galleryImages.first,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                const SizedBox(height: 4),
                Text(
                  '\$${(product.price * quantity).toStringAsFixed(2)} USD',
                  style: const TextStyle(
                    color: AppColors.accentPink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _QtyBtn(
                      icon: Icons.remove,
                      onPressed: () => catalogVm.decreaseCartQuantity(product),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '$quantity',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    _QtyBtn(
                      icon: Icons.add,
                      onPressed: () async {
                        final ok = await catalogVm.addToCart(product);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Stock máximo alcanzado.')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Eliminar',
            onPressed: () => catalogVm.removeProductFromCart(product),
            icon: const Icon(Icons.delete_outline, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _QtyBtn extends StatelessWidget {
  const _QtyBtn({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          border: Border.all(color: AppColors.borderColor),
        ),
        child: Icon(icon, size: 16, color: AppColors.textPrimary),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: highlight ? AppColors.textPrimary : AppColors.textMuted,
              fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: highlight ? AppColors.accentYellow : AppColors.textPrimary,
              fontSize: highlight ? 17 : 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
