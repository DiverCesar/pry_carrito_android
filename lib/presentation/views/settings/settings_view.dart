import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/fcm_service.dart';
import '../../../core/services/haptic_helper.dart';
import '../../../core/services/hardware_bridge_service.dart';
import '../../../core/theme/htmlstore_colors.dart';
import '../../../domain/entities/app_user.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/notification_viewmodel.dart';
import '../../viewmodels/order_viewmodel.dart';
import '../../viewmodels/theme_viewmodel.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  static const String routeName = '/settings';

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  CloudDiagnosticResult? _cloudStatus;
  bool _notificationsAllowed = true;
  bool _checkingCloud = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshDiagnostics();
    });
  }

  Future<void> _refreshDiagnostics() async {
    if (!mounted) return;
    setState(() => _checkingCloud = true);
    final fcm = context.read<FcmService>();
    final hardware = context.read<HardwareBridgeService>();
    final results = await Future.wait<dynamic>([
      fcm.runDiagnostics(),
      hardware.areNotificationsEnabled(),
    ]);
    if (!mounted) return;
    setState(() {
      _cloudStatus = results[0] as CloudDiagnosticResult;
      _notificationsAllowed = results[1] as bool;
      _checkingCloud = false;
    });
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
                'Editar perfil y dirección',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      authVm.updateAvatar(ImageSource.camera);
                    },
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Cámara'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      authVm.updateAvatar(ImageSource.gallery);
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galería'),
                  ),
                ],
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
                decoration: const InputDecoration(
                  labelText: 'Dirección predeterminada',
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

  Future<void> _showChangePasswordDialog(
    BuildContext context,
    AuthViewModel authVm,
  ) async {
    final currentCtrl = TextEditingController();
    final nextCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cambiar contraseña'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña actual'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: nextCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Nueva contraseña (mín. 6 caracteres)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );

    final curr = currentCtrl.text;
    final next = nextCtrl.text;
    currentCtrl.dispose();
    nextCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    try {
      await authVm.changePassword(currentPassword: curr, newPassword: next);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contraseña actualizada correctamente.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    AuthViewModel authVm,
    AppUser user,
  ) async {
    final passwordCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar mi cuenta'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Esta acción eliminará tu cuenta y tus datos de perfil en Firebase y en este dispositivo.',
            ),
            if (user.isPasswordUser) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirma tu contraseña',
                ),
              ),
            ],
          ],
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

    final pwd = passwordCtrl.text;
    passwordCtrl.dispose();
    if (confirmed != true || !context.mounted) return;

    try {
      await authVm.deleteCurrentAccount(currentPassword: pwd);
      if (!context.mounted) return;
      context.read<OrderViewModel>().bindToUser(null);
      context.read<NotificationViewModel>().bindToUser(null);
      Navigator.of(context).pop();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _clearCache(BuildContext context) async {
    final fcm = context.read<FcmService>();
    final bytes = await fcm.clearTemporaryCache();
    await HapticHelper.light();
    if (!context.mounted) return;
    final kb = bytes / 1024;
    final label = kb >= 1024
        ? '${(kb / 1024).toStringAsFixed(2)} MB'
        : '${kb.toStringAsFixed(1)} KB';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Caché temporal limpia ($label liberados).')),
    );
  }

  Future<void> _copyFcmToken(BuildContext context) async {
    final token = _cloudStatus?.fcmToken;
    if (token == null || token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Token FCM aún no disponible.')),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: token));
    await HapticHelper.light();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Token FCM copiado al portapapeles.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.storeColors;
    final textTheme = Theme.of(context).textTheme;
    final authVm = context.watch<AuthViewModel>();
    final themeVm = context.watch<ThemeViewModel>();
    final hardware = context.read<HardwareBridgeService>();
    final user = authVm.currentUser;
    final diag = _cloudStatus;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (user != null) ...[
            _SectionHeading(title: 'Cuenta y seguridad'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline_rounded),
              title: const Text('Editar perfil y foto'),
              subtitle: Text('${user.name} · ${user.phone.isEmpty ? "Sin teléfono" : user.phone}'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _showEditProfileSheet(context, authVm, user),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place_outlined),
              title: const Text('Dirección predeterminada'),
              subtitle: Text(
                user.address.isEmpty ? 'Configurar con GPS' : user.address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.my_location_rounded),
              onTap: () => _showEditProfileSheet(context, authVm, user),
            ),
            if (user.isPasswordUser)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.password_rounded),
                title: const Text('Cambiar contraseña'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _showChangePasswordDialog(context, authVm),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.fingerprint_rounded),
              title: const Text('Confirmación biométrica'),
              subtitle: Text(
                authVm.hardwareSpecs.canAuthenticateBiometrics
                    ? 'Solicita huella o rostro al confirmar compras'
                    : 'Biometría no configurada en este dispositivo',
              ),
              value: user.biometricEnabled,
              onChanged: (value) async {
                final ok = await authVm.toggleBiometricLock(value);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo validar tu biometría en el dispositivo.',
                      ),
                    ),
                  );
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Cerrar sesión'),
              onTap: () async {
                await authVm.logout();
                if (!context.mounted) return;
                context.read<OrderViewModel>().bindToUser(null);
                context.read<NotificationViewModel>().bindToUser(null);
                Navigator.of(context).pop();
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.delete_forever_outlined, color: colors.danger),
              title: Text(
                'Eliminar mi cuenta',
                style: TextStyle(color: colors.danger),
              ),
              onTap: () => _confirmDeleteAccount(context, authVm, user),
            ),
            const Divider(height: AppSpacing.xl),
          ],
          _SectionHeading(title: 'Apariencia y experiencia'),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ThemeMode>(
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
              HapticHelper.selection();
              themeVm.setThemeMode(modes.first);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.vibration_rounded),
            title: const Text('Respuesta háptica'),
            subtitle: const Text('Vibración táctil en gestos y botones'),
            value: themeVm.hapticsEnabled,
            onChanged: themeVm.setHapticsEnabled,
          ),
          const Divider(height: AppSpacing.xl),
          _SectionHeading(title: 'Notificaciones'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Actualizaciones de pedidos'),
            subtitle: Text(
              _notificationsAllowed
                  ? 'Permiso del sistema activo'
                  : 'Permiso bloqueado — toca para activar en Android',
            ),
            trailing: Icon(
              _notificationsAllowed
                  ? Icons.check_circle_outline_rounded
                  : Icons.open_in_new_rounded,
              color: _notificationsAllowed ? colors.success : colors.warning,
            ),
            onTap: () async {
              await hardware.openNotificationSettings();
              await _refreshDiagnostics();
            },
          ),
          if (user != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.campaign_outlined),
              title: const Text('Ofertas y promociones'),
              subtitle: const Text(
                'Suscripción al canal global de promociones HTMLStore',
              ),
              value: user.offersSubscribed,
              onChanged: (value) async {
                final ok = await authVm.toggleOffersSubscription(value);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No se pudo actualizar la suscripción al tópico de ofertas.',
                      ),
                    ),
                  );
                }
              },
            ),
          const Divider(height: AppSpacing.xl),
          _SectionHeading(title: 'Almacenamiento y datos'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Limpiar caché temporal'),
            subtitle: const Text('Elimina facturas PDF temporales en caché'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _clearCache(context),
          ),
          const Divider(height: AppSpacing.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _SectionHeading(title: 'Estado de la nube y acerca de'),
              IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                tooltip: 'Comprobar Firebase',
                onPressed: _checkingCloud ? null : _refreshDiagnostics,
                icon: _checkingCloud
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: (diag?.connected == true)
                              ? colors.success
                              : colors.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          diag == null
                              ? 'Verificando estado de Firebase...'
                              : (diag.connected
                                  ? 'Conectado a Firebase'
                                  : 'Sin conexión a la nube'),
                          style: textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _DiagnosticRow(
                    label: 'Proyecto Firebase',
                    value: diag?.projectId ?? 'htmlstore-espe-movil',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _DiagnosticRow(
                    label: 'Cloud Firestore',
                    value: (diag?.firestoreActive == true)
                        ? 'Activo'
                        : 'Sin respuesta',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _DiagnosticRow(
                    label: 'FCM Push',
                    value: (diag?.fcmToken != null && diag!.fcmToken!.isNotEmpty)
                        ? 'Token registrado'
                        : 'Pendiente',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _copyFcmToken(context),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copiar token FCM'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: Text(
              AppConstants.appVersionDisplay,
              style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: context.storeColors.brandWine,
            ),
      ),
    );
  }
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.storeColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        Text(
          value,
          style: textTheme.bodyMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
