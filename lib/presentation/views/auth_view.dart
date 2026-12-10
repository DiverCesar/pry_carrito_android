import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/order_viewmodel.dart';
import '../widgets/cyber_hud_frame.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key, this.asStandalonePage = false});

  final bool asStandalonePage;

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  bool _isRegisterMode = false;
  final _loginEmailCtrl = TextEditingController();
  final _loginPassCtrl = TextEditingController();

  final _regNameCtrl = TextEditingController();
  final _regEmailCtrl = TextEditingController();
  final _regPassCtrl = TextEditingController();
  final _regPhoneCtrl = TextEditingController();
  final _regAddressCtrl = TextEditingController();
  String? _pendingAvatarPath;

  @override
  void dispose() {
    _loginEmailCtrl.dispose();
    _loginPassCtrl.dispose();
    _regNameCtrl.dispose();
    _regEmailCtrl.dispose();
    _regPassCtrl.dispose();
    _regPhoneCtrl.dispose();
    _regAddressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(ImageSource source, {bool forLoggedUser = false}) async {
    final authVm = context.read<AuthViewModel>();
    try {
      if (forLoggedUser) {
        await authVm.updateAvatar(source);
      } else {
        final path = await authVm.pickAndPersistImage(source);
        if (path != null && mounted) {
          setState(() => _pendingAvatarPath = path);
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo acceder a imagen/cámara: $e')),
      );
    }
  }

  void _showAvatarSourceSheet({required bool forLoggedUser}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.accentBlue),
              title: const Text('Tomar foto con cámara'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAvatar(ImageSource.camera, forLoggedUser: forLoggedUser);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.accentPink),
              title: const Text('Subir imagen desde archivo / galería'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAvatar(ImageSource.gallery, forLoggedUser: forLoggedUser);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitLogin() async {
    final authVm = context.read<AuthViewModel>();
    try {
      await authVm.login(
        email: _loginEmailCtrl.text,
        password: _loginPassCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bienvenido, ${authVm.currentUser?.name}')),
      );
      if (widget.asStandalonePage) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _submitRegister() async {
    final authVm = context.read<AuthViewModel>();
    try {
      await authVm.register(
        name: _regNameCtrl.text,
        email: _regEmailCtrl.text,
        password: _regPassCtrl.text,
        phone: _regPhoneCtrl.text,
        address: _regAddressCtrl.text,
        avatarPath: _pendingAvatarPath,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cuenta creada e iniciada correctamente.')),
      );
      if (widget.asStandalonePage) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _showApiSettingsDialog() async {
    final orderVm = context.read<OrderViewModel>();
    final ctrl = TextEditingController(text: orderVm.apiBaseUrl);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Endpoint API REST / FCM'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Configura la URL base del servidor Node.js que despacha notificaciones push y sincroniza pedidos.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(labelText: 'URL API REST'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              await orderVm.updateApiUrl(ctrl.text);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Guardar y Probar'),
          ),
        ],
      ),
    );
  }

  void _showPrivacyDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privacidad y Seguridad de Datos'),
        content: const SingleChildScrollView(
          child: Text(
            '• Cámara y Galería: Se usan únicamente cuando decides capturar o subir tu foto de perfil o imagen de producto.\n\n'
            '• Biometría: La verificación de huella o PIN se procesa localmente mediante el sistema operativo Android (BiometricPrompt) sin almacenar datos biométricos.\n\n'
            '• Sensores (Giroscopio/Acelerómetro): Procesamiento local en tiempo real para parallax HUD y Shake Deal.\n\n'
            '• Notificaciones: Alertas sobre confirmación y estado de pedidos.\n\n'
            '• Eliminación de cuenta: Puedes borrar tu cuenta y datos locales en cualquier momento desde este perfil.',
            style: TextStyle(fontSize: 12.5, height: 1.45),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Cuenta'),
        content: const Text(
          'Esta acción eliminará permanentemente tu perfil, historial de pedidos y notificaciones locales.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar definitivamente'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await context.read<AuthViewModel>().deleteCurrentAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authVm = context.watch<AuthViewModel>();
    final orderVm = context.watch<OrderViewModel>();
    final user = authVm.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text(user == null ? 'ACCESO HTMLSTORE' : 'MI PERFIL'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: user == null
            ? _buildAuthForms(authVm)
            : _buildProfileView(authVm, orderVm, user),
      ),
    );
  }

  Widget _buildAuthForms(AuthViewModel authVm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Iniciar sesión')),
            ButtonSegment(value: true, label: Text('Crear cuenta')),
          ],
          selected: {_isRegisterMode},
          onSelectionChanged: (v) => setState(() => _isRegisterMode = v.first),
        ),
        const SizedBox(height: 16),
        if (!_isRegisterMode)
          CyberHudFrame(
            accentColor: AppColors.accentBlue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _loginEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _loginPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: authVm.isBusy ? null : _submitLogin,
                  child: const Text('Entrar a HTMLStore'),
                ),
                const SizedBox(height: 14),
                const Text(
                  'CUENTAS DEMO (VERIFICACIÓN HASH SHA-256)',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        _loginEmailCtrl.text = 'cliente@htmlstore.ec';
                        _loginPassCtrl.text = 'Cliente#2026';
                      },
                      icon: const Icon(Icons.person, size: 16),
                      label: const Text('Cliente Demo'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        _loginEmailCtrl.text = 'admin@htmlstore.ec';
                        _loginPassCtrl.text = 'Admin#2026';
                      },
                      icon: const Icon(Icons.admin_panel_settings, size: 16),
                      label: const Text('Admin Demo'),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          CyberHudFrame(
            accentColor: AppColors.accentPink,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: AppColors.surfaceElevated,
                        backgroundImage: _pendingAvatarPath != null &&
                                File(_pendingAvatarPath!).existsSync()
                            ? FileImage(File(_pendingAvatarPath!))
                            : null,
                        child: _pendingAvatarPath == null
                            ? const Icon(Icons.person_add_alt_1, size: 36, color: AppColors.accentBlue)
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _pickAvatar(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt, size: 16),
                            label: const Text('Cámara'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _pickAvatar(ImageSource.gallery),
                            icon: const Icon(Icons.upload_file, size: 16),
                            label: const Text('Archivo / Galería'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _regNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _regEmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _regPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña (mín. 6 caracteres)',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _regPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Teléfono',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _regAddressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Dirección de entrega',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: authVm.isBusy ? null : _submitRegister,
                  child: const Text('Registrar Cuenta'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildProfileView(AuthViewModel authVm, OrderViewModel orderVm, dynamic user) {
    final hasLocalAvatar =
        user.avatarPath != null && File(user.avatarPath!).existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CyberHudFrame(
          accentColor: user.isAdmin ? AppColors.accentPink : AppColors.accentBlue,
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _showAvatarSourceSheet(forLoggedUser: true),
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 38,
                      backgroundColor: AppColors.surfaceElevated,
                      backgroundImage:
                          hasLocalAvatar ? FileImage(File(user.avatarPath!)) : null,
                      child: !hasLocalAvatar
                          ? const Icon(Icons.person, size: 36, color: AppColors.accentBlue)
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: AppColors.accentPink,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    CyberTag(
                      label: user.isAdmin ? 'ROL: ADMINISTRADOR' : 'ROL: CLIENTE',
                      color: user.isAdmin ? AppColors.accentPink : AppColors.accentBlue,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CyberHudFrame(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.camera_enhance_outlined, color: AppColors.accentBlue),
                title: const Text('Cambiar foto de perfil'),
                subtitle: const Text('Cámara o archivo desde galería'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showAvatarSourceSheet(forLoggedUser: true),
              ),
              const Divider(color: AppColors.borderColor),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.fingerprint, color: AppColors.accentYellow),
                title: const Text('Confirmación biométrica al comprar'),
                subtitle: Text(
                  authVm.hardwareSpecs.canAuthenticateBiometrics
                      ? 'Protege tus pedidos con huella o PIN'
                      : 'Sin biometría/PIN configurado en el equipo',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                value: user.biometricEnabled,
                onChanged: authVm.hardwareSpecs.canAuthenticateBiometrics
                    ? (val) async {
                        final ok = await authVm.toggleBiometricLock(val);
                        if (!ok && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('No se completó la verificación biométrica.'),
                            ),
                          );
                        }
                      }
                    : null,
              ),
              const Divider(color: AppColors.borderColor),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.api, color: AppColors.accentBlue),
                title: const Text('Servidor REST & Push'),
                subtitle: Text(
                  orderVm.restServerOnline
                      ? 'En línea: ${orderVm.apiBaseUrl}'
                      : 'Fallback local (${orderVm.apiBaseUrl})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.tune),
                onTap: _showApiSettingsDialog,
              ),
              const Divider(color: AppColors.borderColor),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.successGreen),
                title: const Text('Privacidad y Seguridad de Datos'),
                subtitle: const Text('Cumplimiento Google Play'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _showPrivacyDialog,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: authVm.logout,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _confirmDeleteAccount,
          style: TextButton.styleFrom(foregroundColor: AppColors.dangerRed),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Eliminar mi cuenta y datos'),
        ),
      ],
    );
  }
}
