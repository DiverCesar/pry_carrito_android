import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/product.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/catalog_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import '../widgets/cyber_hud_frame.dart';
import '../widgets/product_image_view.dart';

class AdminView extends StatefulWidget {
  const AdminView({super.key});

  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  int _section = 0; // 0: Pedidos, 1: Catálogo, 2: Usuarios

  Future<void> _openProductForm({Product? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(2) : '',
    );
    final stockCtrl = TextEditingController(
      text: existing != null ? existing.stock.toString() : '5',
    );
    final skuCtrl = TextEditingController(
      text: existing?.sku ?? 'HS-NEW-${DateTime.now().millisecondsSinceEpoch % 1000}',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String category = existing?.category ?? 'Consola';
    String? customPhoto = existing?.galleryPaths.firstOrNull;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'NUEVO ARTÍCULO' : 'EDITAR ARTÍCULO',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final path = await context
                            .read<AuthViewModel>()
                            .pickAndPersistImage(ImageSource.camera);
                        if (path != null) {
                          setModalState(() => customPhoto = path);
                        }
                      },
                      icon: const Icon(Icons.camera_alt, size: 16),
                      label: const Text('Foto Cámara'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final path = await context
                            .read<AuthViewModel>()
                            .pickAndPersistImage(ImageSource.gallery);
                        if (path != null) {
                          setModalState(() => customPhoto = path);
                        }
                      },
                      icon: const Icon(Icons.photo_library, size: 16),
                      label: const Text('Galería'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nombre del producto'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Precio USD'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: stockCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Stock'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: AppColors.surfaceElevated,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: const ['Consola', 'Accesorio', 'Pokémon', 'Celular']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: skuCtrl,
                  decoration: const InputDecoration(labelText: 'SKU'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final price = double.tryParse(priceCtrl.text.trim()) ?? -1;
                    final stock = int.tryParse(stockCtrl.text.trim()) ?? -1;
                    if (name.isEmpty || price < 0 || stock < 0) return;

                    final catalogVm = context.read<CatalogViewModel>();
                    final id = existing?.id ??
                        (catalogVm.products.isEmpty
                            ? 100
                            : catalogVm.products
                                    .map((p) => p.id)
                                    .reduce((a, b) => a > b ? a : b) +
                                1);
                    final gallery = customPhoto != null
                        ? [customPhoto!]
                        : (existing?.galleryPaths ??
                            ['lib/assets/img/logo.png']);

                    await catalogVm.upsertProduct(
                      Product(
                        id: id,
                        sku: skuCtrl.text.trim(),
                        name: name,
                        price: price,
                        category: category,
                        stock: stock,
                        description: descCtrl.text.trim().isEmpty
                            ? 'Artículo agregado desde Panel Admin.'
                            : descCtrl.text.trim(),
                        galleryPaths: gallery,
                        featured: existing?.featured ?? false,
                      ),
                    );
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('Guardar Artículo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel>();
    final catalogVm = context.watch<CatalogViewModel>();
    final orderVm = context.watch<OrderViewModel>();

    if (!authVm.isAdmin) {
      return const Scaffold(
        body: Center(
          child: Text('Acceso restringido exclusivamente a rol Administrador.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('CONSOLA ADMIN'),
        actions: [
          if (_section == 1)
            IconButton(
              tooltip: 'Nuevo producto',
              onPressed: () => _openProductForm(),
              icon: const Icon(Icons.add_box_outlined, color: AppColors.accentBlue),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Pedidos')),
                ButtonSegment(value: 1, label: Text('Catálogo')),
                ButtonSegment(value: 2, label: Text('Usuarios')),
              ],
              selected: {_section},
              onSelectionChanged: (v) {
                setState(() => _section = v.first);
                if (_section == 2) {
                  authVm.refreshUsersIfAdmin();
                }
              },
            ),
          ),
          Expanded(
            child: switch (_section) {
              0 => _buildOrdersTab(authVm, orderVm),
              1 => _buildCatalogTab(catalogVm),
              _ => _buildUsersTab(authVm),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab(AuthViewModel authVm, OrderViewModel orderVm) {
    final orders = orderVm.orders;
    if (orders.isEmpty) {
      return const Center(
        child: Text('No hay pedidos registrados.', style: TextStyle(color: AppColors.textMuted)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final Order order = orders[index];
        return CyberHudFrame(
          accentColor: AppColors.accentPink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(order.id, style: const TextStyle(fontWeight: FontWeight.w900)),
                  CyberTag(label: order.status.toUpperCase(), color: AppColors.accentBlue),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${order.userName} · \$${order.total.toStringAsFixed(2)} USD',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: AppConstants.orderStatuses.map((status) {
                  final active = order.status == status;
                  return ChoiceChip(
                    label: Text(status, style: const TextStyle(fontSize: 11)),
                    selected: active,
                    selectedColor: AppColors.accentPink,
                    onSelected: active
                        ? null
                        : (_) async {
                            await orderVm.advanceOrderStatus(
                              actor: authVm.currentUser!,
                              order: order,
                              nextStatus: status,
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Estado actualizado a $status y Push enviado.',
                                  ),
                                ),
                              );
                            }
                          },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCatalogTab(CatalogViewModel catalogVm) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: catalogVm.products.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final p = catalogVm.products[index];
        return CyberHudFrame(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                color: Colors.white,
                padding: const EdgeInsets.all(4),
                child: ProductImageView(image: p.galleryImages.first, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '\$${p.price.toStringAsFixed(2)} · Stock: ${p.stock} · ${p.category}',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: AppColors.surfaceElevated,
                onSelected: (op) {
                  if (op == 'edit') {
                    _openProductForm(existing: p);
                  } else if (op == 'delete') {
                    catalogVm.deleteProduct(p.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUsersTab(AuthViewModel authVm) {
    final users = authVm.users;
    if (users.isEmpty) {
      return const Center(child: Text('Sin usuarios registrados.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: users.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final u = users[index];
        return CyberHudFrame(
          child: Row(
            children: [
              const Icon(Icons.person_outline, color: AppColors.accentBlue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(u.email, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
              ),
              CyberTag(
                label: u.role.toUpperCase(),
                color: u.isAdmin ? AppColors.accentPink : AppColors.accentBlue,
              ),
            ],
          ),
        );
      },
    );
  }
}
