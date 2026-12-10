import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/app_user.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';
import '../../viewmodels/theme_viewmodel.dart';
import '../auth/auth_view.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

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

  Future<void> _showEditProfileSheet(
    BuildContext context,
    AuthViewModel authVm,
    AppUser user,
  ) async {
    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: user.phone);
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
                'Editar perfil',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Teléfono'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Dirección'),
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
                    name: nameCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    address: addressCtrl.text.trim(),
                  );
                  if (sheetCtx.mounted) {
                    Navigator.of(sheetCtx).pop();
                  }
                },
                child: const Text('Guardar cambios'),
              ),
            ],
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    addressCtrl.dispose();
  }

  void _showPrivacyDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Privacidad y datos'),
        content: const Text(
          'HTMLStore utiliza la cámara únicamente cuando decides actualizar '
          'tu foto de perfil o agregar imágenes de catálogo, la ubicación '
          'cuando solicitas autocompletar tu dirección de entrega y la '
          'biometría del sistema para confirmar compras si activas esa opción.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AuthViewModel authVm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar cuenta'),
        content: const Text(
          'Se eliminarán tu sesión y datos de perfil almacenados en este dispositivo. ¿Deseas continuar?',
        ),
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
    if (confirmed == true) {
      await authVm.deleteCurrentAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final themeVm = context.watch<ThemeViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final user = authVm.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Perfil')),
        body: const AuthView(),
      );
    }

    final hasAvatar =
        user.avatarPath != null && File(user.avatarPath!).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Editar perfil',
            onPressed: () => _showEditProfileSheet(context, authVm, user),
            icon: const Icon(Icons.edit_outlined),
          ),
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
                          backgroundImage:
                              hasAvatar ? FileImage(File(user.avatarPath!)) : null,
                          child: hasAvatar
                              ? null
                              : Text(
                                  user.name.isNotEmpty
                                      ? user.name[0].toUpperCase()
                                      : 'U',
                                  style: textTheme.titleLarge?.copyWith(
                                    color: colors.brandWine,
                                  ),
                                ),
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
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: colors.brandWine.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            user.isAdmin ? 'Administrador' : 'Cliente',
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.brandWine,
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
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: const Text('Teléfono'),
                  subtitle: Text(
                    user.phone.isEmpty ? 'Sin registrar' : user.phone,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: const Text('Dirección de entrega'),
                  subtitle: Text(
                    user.address.isEmpty ? 'Sin registrar' : user.address,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Apariencia', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('Sistema'),
                        icon: Icon(Icons.brightness_auto_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Claro'),
                        icon: Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Oscuro'),
                        icon: Icon(Icons.dark_mode_outlined),
                      ),
                    ],
                    selected: {themeVm.themeMode},
                    onSelectionChanged: (modes) {
                      HapticFeedback.selectionClick();
                      themeVm.setThemeMode(modes.first);
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: AppSpacing.xl),
          Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.fingerprint_rounded),
                title: const Text('Confirmar compras con huella / rostro'),
                subtitle: Text(
                  authVm.hardwareSpecs.canAuthenticateBiometrics
                      ? 'Solicita verificación biométrica al confirmar'
                      : 'Biometría no configurada en este dispositivo',
                ),
                value: user.biometricEnabled,
                onChanged: (value) async {
                  final ok = await authVm.toggleBiometricLock(value);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'No se pudo verificar tu biometría en el dispositivo.',
                        ),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacidad y seguridad de datos'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _showPrivacyDialog(context),
              ),
            ],
          ),
          const Divider(height: AppSpacing.xl),
          Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Cerrar sesión'),
                onTap: () async {
                  await authVm.logout();
                  await orderVm.refreshOrders();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: colors.danger,
                ),
                title: Text(
                  'Eliminar mi cuenta',
                  style: TextStyle(color: colors.danger),
                ),
                onTap: () => _confirmDeleteAccount(context, authVm),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
