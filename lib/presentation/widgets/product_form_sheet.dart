import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/htmlstore_colors.dart';
import '../../domain/entities/product.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/store_viewmodel.dart';

class ProductFormSheet extends StatefulWidget {
  const ProductFormSheet({super.key, this.existing});

  final Product? existing;

  static Future<void> show(BuildContext context, {Product? existing}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProductFormSheet(existing: existing),
    );
  }

  @override
  State<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<ProductFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _descCtrl;
  late String _category;
  String? _photoPath;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _priceCtrl = TextEditingController(
      text: p != null ? p.price.toStringAsFixed(2) : '',
    );
    _stockCtrl = TextEditingController(
      text: p != null ? p.stock.toString() : '5',
    );
    _skuCtrl = TextEditingController(
      text: p?.sku ?? 'HS-${DateTime.now().millisecondsSinceEpoch % 10000}',
    );
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _category = p?.category ?? 'Consola';
    _photoPath = p?.galleryPaths.firstOrNull;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _skuCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final path = await context.read<AuthViewModel>().pickAndPersistImage(source);
      if (path != null && mounted) {
        setState(() => _photoPath = path);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo cargar la imagen.')),
      );
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim()) ?? -1;
    final stock = int.tryParse(_stockCtrl.text.trim()) ?? -1;
    if (name.isEmpty || price < 0 || stock < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Completa nombre, precio y stock válidos.')),
      );
      return;
    }

    final storeVm = context.read<StoreViewModel>();
    final nextId = widget.existing?.id ??
        (storeVm.products.isEmpty
            ? 100
            : storeVm.products.map((e) => e.id).reduce((a, b) => a > b ? a : b) + 1);

    final gallery = _photoPath != null
        ? [_photoPath!]
        : (widget.existing?.galleryPaths ?? ['lib/assets/img/logo.png']);

    await storeVm.upsertProduct(
      Product(
        id: nextId,
        sku: _skuCtrl.text.trim(),
        name: name,
        price: price,
        category: _category,
        stock: stock,
        description: _descCtrl.text.trim().isEmpty
            ? 'Artículo disponible en HTMLStore.'
            : _descCtrl.text.trim(),
        galleryPaths: gallery,
        featured: widget.existing?.featured ?? false,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) => Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.hairline,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              widget.existing == null ? 'Nuevo producto' : 'Editar producto',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_photoPath != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: SizedBox(
                    height: 140,
                    child: _photoPath!.startsWith('lib/assets/')
                        ? Image.asset(_photoPath!, fit: BoxFit.contain)
                        : File(_photoPath!).existsSync()
                            ? Image.file(File(_photoPath!), fit: BoxFit.cover)
                            : Image.asset('lib/assets/img/logo.png', fit: BoxFit.contain),
                  ),
                ),
              ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                  label: const Text('Tomar foto'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded, size: 18),
                  label: const Text('Galería'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nombre del producto'),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Precio USD'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    controller: _stockCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Stock'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: const ['Consola', 'Accesorio', 'Pokémon', 'Celular']
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _skuCtrl,
              decoration: const InputDecoration(labelText: 'Código SKU'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: _save,
              child: const Text('Guardar producto'),
            ),
          ],
        ),
      ),
    );
  }
}
