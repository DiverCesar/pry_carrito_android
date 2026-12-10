import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/app_user.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../auth/auth_view.dart';
import '../settings/settings_view.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({
    super.key,
    this.onOpenOrders,
    this.onOpenFavorites,
  });

  final VoidCallback? onOpenOrders;
  final VoidCallback? onOpenFavorites;

  ImageProvider? _avatarImageProvider(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return NetworkImage(path);
    }
    final file = File(path);
    if (file.existsSync()) {
      return FileImage(file);
    }
    return null;
  }

  Future<void> _showAvatarPicker(
    BuildContext context,
    AuthViewModel authVm,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Tomar foto'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  authVm.updateAvatar(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Elegir de galería'),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  authVm.updateAvatar(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddressSheet(
    BuildContext context,
    AuthViewModel authVm,
    AppUser user,
  ) async {
    final addressCtrl = TextEditingController(text: user.address);
    var locating = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Dirección de entrega',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Dirección guardada',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: locating
                      ? null
                      : () async {
                          setModalState(() => locating = true);
                          final res = await authVm.fetchCurrentGpsAddress();
                          if (res.success && (res.address ?? '').isNotEmpty) {
                            addressCtrl.text = res.address!;
                          }
                          if (ctx.mounted) {
                            setModalState(() => locating = false);
                          }
                        },
                  icon: const Icon(Icons.my_location_rounded),
                  label: const Text('Usar mi ubicación actual'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () async {
                  await authVm.updateProfileInfo(
                    name: user.name,
                    phone: user.phone,
                    address: addressCtrl.text.trim(),
                  );
                  if (sheetCtx.mounted) {
                    Navigator.of(sheetCtx).pop();
                  }
                },
                child: const Text('Guardar dirección'),
              ),
            ],
          ),
        ),
      ),
    );
    addressCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final user = authVm.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Perfil'),
          actions: [
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: 'Ajustes',
              onPressed: () =>
                  Navigator.of(context).pushNamed(SettingsView.routeName),
              icon: const Icon(Icons.settings_outlined),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
        body: const AuthView(),
      );
    }

    final avatarProvider = _avatarImageProvider(user.avatarPath);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Ajustes',
            onPressed: () =>
                Navigator.of(context).pushNamed(SettingsView.routeName),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _showAvatarPicker(context, authVm),
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: colors.elevatedSurface,
                          backgroundImage: avatarProvider,
                          child: avatarProvider == null
                              ? Text(
                                  user.name.isNotEmpty
                                      ? user.name[0].toUpperCase()
                                      : 'U',
                                  style: textTheme.titleLarge?.copyWith(
                                    color: colors.brandWine,
                                  ),
                                )
                              : null,
                        ),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: colors.brandWine,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.photo_camera_outlined,
                            size: 14,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          user.email,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        if (user.isAdmin) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colors.brandWine.withValues(alpha: 0.14),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              'Admin',
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.brandWine,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Accesos rápidos',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Mis pedidos'),
            subtitle: const Text('Consulta historial y comprobantes PDF'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenOrders,
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.favorite_border_rounded),
            title: const Text('Favoritos'),
            subtitle: const Text('Productos guardados en tu catálogo'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenFavorites,
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.place_outlined),
            title: const Text('Direcciones guardadas'),
            subtitle: Text(
              user.address.isEmpty ? 'Agrega una dirección con GPS' : user.address,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showAddressSheet(context, authVm, user),
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Ajustes'),
            subtitle: const Text(
              'Cuenta, tema, notificaciones, almacenamiento y estado Firebase',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () =>
                Navigator.of(context).pushNamed(SettingsView.routeName),
          ),
        ],
      ),
    );
  }
}
