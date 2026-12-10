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
    final result = await showModalBottomSheet<_EditProfileResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditProfileSheet(user: user, authVm: authVm),
    );
    if (result == null || !context.mounted) return;

    if (result.pickAvatarSource != null) {
      await authVm.updateAvatar(result.pickAvatarSource!);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto de perfil actualizada.')),
        );
      }
      return;
    }

    await authVm.updateProfileInfo(
      name: result.name ?? user.name,
      phone: result.phone ?? user.phone,
      address: result.address ?? user.address,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perfil y dirección actualizados.')),
      );
    }
  }

  Future<void> _showChangePasswordDialog(
    BuildContext context,
    AuthViewModel authVm,
  ) async {
    final result = await showDialog<_ChangePasswordPayload>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (result == null || !context.mounted) return;

    try {
      await authVm.changePassword(
        currentPassword: result.currentPassword,
        newPassword: result.newPassword,
      );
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
    final result = await showDialog<_DeleteAccountPayload>(
      context: context,
      builder: (_) => _DeleteAccountDialog(
        requirePassword: user.isPasswordUser,
      ),
    );
    if (result == null || !result.confirmed || !context.mounted) return;

    try {
      await authVm.deleteCurrentAccount(currentPassword: result.password);
      if (!context.mounted) return;
      context.read<OrderViewModel>().bindToUser(null);
      context.read<NotificationViewModel>().bindToUser(null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cuenta eliminada correctamente.')),
      );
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
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (value
                              ? 'Confirmación biométrica activada.'
                              : 'Confirmación biométrica desactivada.')
                          : 'No se pudo validar tu biometría en el dispositivo.',
                    ),
                  ),
                );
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
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sesión cerrada.')),
                );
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
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (value
                              ? 'Suscrito a ofertas y promociones.'
                              : 'Suscripción a ofertas desactivada.')
                          : 'No se pudo actualizar la suscripción al tópico de ofertas.',
                    ),
                  ),
                );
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

class _EditProfileResult {
  const _EditProfileResult({
    this.name,
    this.phone,
    this.address,
    this.pickAvatarSource,
  });

  final String? name;
  final String? phone;
  final String? address;
  final ImageSource? pickAvatarSource;
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.user,
    required this.authVm,
  });

  final AppUser user;
  final AuthViewModel authVm;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.name);
    _phoneCtrl = TextEditingController(text: widget.user.phone);
    _addressCtrl = TextEditingController(text: widget.user.address);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final res = await widget.authVm.fetchCurrentGpsAddress();
    if (!mounted) return;
    if (res.success && (res.address ?? '').isNotEmpty) {
      _addressCtrl.text = res.address!;
    }
    setState(() => _locating = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Editar perfil y dirección',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.of(context).pop(
                      const _EditProfileResult(
                        pickAvatarSource: ImageSource.camera,
                      ),
                    );
                  },
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Cámara'),
                ),
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    Navigator.of(context).pop(
                      const _EditProfileResult(
                        pickAvatarSource: ImageSource.gallery,
                      ),
                    );
                  },
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galería'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Teléfono'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _addressCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Dirección predeterminada',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _locating ? null : _locate,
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
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: () {
                FocusManager.instance.primaryFocus?.unfocus();
                Navigator.of(context).pop(
                  _EditProfileResult(
                    name: _nameCtrl.text.trim(),
                    phone: _phoneCtrl.text.trim(),
                    address: _addressCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('Guardar cambios'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordPayload {
  const _ChangePasswordPayload({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _currentCtrl = TextEditingController();
  final TextEditingController _nextCtrl = TextEditingController();

  @override
  void dispose() {
    _currentCtrl.dispose();
    _nextCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambiar contraseña'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _currentCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Contraseña actual'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _nextCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Nueva contraseña (mín. 6 caracteres)',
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
          onPressed: () => Navigator.of(context).pop(
            _ChangePasswordPayload(
              currentPassword: _currentCtrl.text,
              newPassword: _nextCtrl.text,
            ),
          ),
          child: const Text('Actualizar'),
        ),
      ],
    );
  }
}

class _DeleteAccountPayload {
  const _DeleteAccountPayload({
    required this.confirmed,
    required this.password,
  });

  final bool confirmed;
  final String password;
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.requirePassword});

  final bool requirePassword;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eliminar mi cuenta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Esta acción eliminará tu cuenta y tus datos de perfil en Firebase y en este dispositivo.',
          ),
          if (widget.requirePassword) ...[
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _passwordCtrl,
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
          onPressed: () => Navigator.of(context).pop(
            const _DeleteAccountPayload(confirmed: false, password: ''),
          ),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _DeleteAccountPayload(
              confirmed: true,
              password: _passwordCtrl.text,
            ),
          ),
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}
