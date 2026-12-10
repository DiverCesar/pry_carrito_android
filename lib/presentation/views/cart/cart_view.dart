import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/order.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/cart_viewmodel.dart';
import '../../viewmodels/notification_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';
import '../../viewmodels/store_viewmodel.dart';
import '../../widgets/product_image_view.dart';
import '../auth/auth_view.dart';

class CartView extends StatefulWidget {
  const CartView({super.key});

  static const String routeName = '/cart';

  @override
  State<CartView> createState() => _CartViewState();
}

class _CartViewState extends State<CartView> {
  final TextEditingController _addressCtrl = TextEditingController();
  String _deliveryMode = 'Retiro en tienda';
  bool _locating = false;
  bool _addressSeeded = false;

  @override
  void dispose() {
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _fillCurrentAddress(AuthViewModel authVm) async {
    setState(() => _locating = true);
    final res = await authVm.fetchCurrentGpsAddress();
    if (!mounted) return;
    setState(() => _locating = false);
    if (res.success && (res.address ?? '').isNotEmpty) {
      _addressCtrl.text = res.address!;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dirección actualizada con tu ubicación.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.errorMessage ?? 'No se pudo obtener tu ubicación actual.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmCheckout(BuildContext context) async {
    final authVm = context.read<AuthViewModel>();
    final storeVm = context.read<StoreViewModel>();
    final cartVm = context.read<CartViewModel>();
    final orderVm = context.read<OrderViewModel>();
    final notifVm = context.read<NotificationViewModel>();

    if (!authVm.isLoggedIn) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Inicia sesión')),
            body: const AuthView(),
          ),
        ),
      );
      if (!context.mounted || !authVm.isLoggedIn) return;
    }

    var user = authVm.currentUser!;
    if (_deliveryMode == 'Envío a domicilio') {
      final address = _addressCtrl.text.trim();
      if (address.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ingresa una dirección de entrega o usa tu ubicación.'),
          ),
        );
        return;
      }
      if (address != user.address) {
        await authVm.updateProfileInfo(
          name: user.name,
          phone: user.phone,
          address: address,
        );
        user = authVm.currentUser!;
      }
    }

    final total = cartVm.totalFor(storeVm.products);
    if (user.biometricEnabled) {
      final verified = await authVm.verifyBiometricChallenge(
        reason: 'Confirma tu compra por \$${total.toStringAsFixed(2)}',
      );
      if (!verified) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Confirmación biométrica cancelada.'),
            ),
          );
        }
        return;
      }
    }

    try {
      final order = await orderVm.checkout(
        user: user,
        products: storeVm.products,
        cartQuantities: cartVm.quantities,
        deliveryMode: _deliveryMode,
      );
      await Future.wait([
        cartVm.clearCart(),
        storeVm.loadStore(),
        notifVm.refresh(),
      ]);
      if (!context.mounted) return;
      await _showOrderConfirmationDialog(context, orderVm, order, user.name);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _showOrderConfirmationDialog(
    BuildContext context,
    OrderViewModel orderVm,
    Order order,
    String userName,
  ) async {
    final user = context.read<AuthViewModel>().currentUser;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pedido confirmado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tu pedido ${order.id} fue registrado.'),
            const SizedBox(height: AppSpacing.sm),
            Text('Estado: ${order.status}'),
            Text(
              'Total: \$${order.total.toStringAsFixed(2)}',
              style: Theme.of(dialogContext).textTheme.titleMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
          ],
        ),
        actions: [
          if (user != null)
            TextButton.icon(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                final res = await orderVm.shareInvoice(order: order, user: user);
                if (!res.ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res.errorMessage ?? 'No se pudo compartir el PDF.',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Compartir PDF'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
    if (context.mounted) {
      Navigator.of(context).pop();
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

    if (!_addressSeeded && (authVm.currentUser?.address ?? '').isNotEmpty) {
      _addressCtrl.text = authVm.currentUser!.address;
      _addressSeeded = true;
    }

    final items = cartVm.itemsIn(storeVm.products);
    final subtotal = cartVm.subtotalFor(storeVm.products);
    final iva = cartVm.ivaFor(storeVm.products);
    final total = cartVm.totalFor(storeVm.products);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Carrito'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: 'Vaciar carrito',
              onPressed: () {
                HapticFeedback.mediumImpact();
                cartVm.clearCart();
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.shopping_bag_outlined,
                      size: 56,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Tu carrito está vacío',
                      style: textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Explora el catálogo para agregar productos.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                ...items.map((product) {
                  final qty = cartVm.quantities[product.id] ?? 1;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Dismissible(
                      key: ValueKey('cart-item-${product.id}'),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) {
                        final removedQty = qty;
                        cartVm.removeProduct(product);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              duration: const Duration(seconds: 5),
                              content: Text('${product.name} eliminado del carrito'),
                              action: SnackBarAction(
                                label: 'Deshacer',
                                onPressed: () => cartVm.addProduct(
                                  product,
                                  amount: removedQty,
                                ),
                              ),
                            ),
                          );
                      },
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        decoration: BoxDecoration(
                          color: colors.danger,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: Theme.of(context).colorScheme.onError,
                        ),
                      ),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppRadius.card),
                                child: SizedBox(
                                  width: 64,
                                  height: 64,
                                  child: ProductImageView(
                                    image: product.galleryImages.first,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      '\$${(product.price * qty).toStringAsFixed(2)}',
                                      style: textTheme.titleMedium?.copyWith(
                                        color: colors.brandWine,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    tooltip: 'Reducir',
                                    onPressed: () =>
                                        cartVm.decreaseProduct(product),
                                    icon: const Icon(Icons.remove_rounded),
                                  ),
                                  Text(
                                    '$qty',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    tooltip: 'Aumentar',
                                    onPressed: () => cartVm.addProduct(product),
                                    icon: const Icon(Icons.add_rounded),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Entrega',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'Retiro en tienda',
                      label: Text('Retiro en tienda'),
                      icon: Icon(Icons.storefront_outlined),
                    ),
                    ButtonSegment(
                      value: 'Envío a domicilio',
                      label: Text('A domicilio'),
                      icon: Icon(Icons.local_shipping_outlined),
                    ),
                  ],
                  selected: {_deliveryMode},
                  onSelectionChanged: (selection) {
                    HapticFeedback.selectionClick();
                    setState(() => _deliveryMode = selection.first);
                  },
                ),
                if (_deliveryMode == 'Envío a domicilio') ...[
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Dirección de entrega',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed:
                          _locating ? null : () => _fillCurrentAddress(authVm),
                      icon: _locating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: const Text('Usar mi ubicación actual'),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: [
                        _SummaryRow(label: 'Subtotal', value: subtotal),
                        const SizedBox(height: AppSpacing.sm),
                        _SummaryRow(label: 'IVA (15%)', value: iva),
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.md,
                          ),
                          child: Divider(height: 1),
                        ),
                        _SummaryRow(
                          label: 'Total',
                          value: total,
                          emphasize: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: FilledButton.icon(
                  onPressed:
                      orderVm.isProcessing ? null : () => _confirmCheckout(context),
                  icon: orderVm.isProcessing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    orderVm.isProcessing
                        ? 'Procesando pedido...'
                        : 'Confirmar compra (\$${total.toStringAsFixed(2)})',
                  ),
                ),
              ),
            ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final double value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.storeColors;
    final style = emphasize
        ? textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.brandWine,
            fontFeatures: const [FontFeature.tabularFigures()],
          )
        : textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: emphasize ? textTheme.titleMedium : style),
        Text('\$${value.toStringAsFixed(2)}', style: style),
      ],
    );
  }
}
