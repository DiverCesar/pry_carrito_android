import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/services/hardware_bridge_service.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._authRepository,
    required this._hardwareService,
  });

  final AuthRepository _authRepository;
  final HardwareBridgeService _hardwareService;
  final ImagePicker _imagePicker = ImagePicker();

  AppUser? _currentUser;
  List<AppUser> _users = const [];
  HardwareSpecs _hardwareSpecs = HardwareSpecs.fallback();
  bool _isBusy = false;
  bool _biometricVerifiedThisSession = false;

  AppUser? get currentUser => _currentUser;
  List<AppUser> get users => _users;
  HardwareSpecs get hardwareSpecs => _hardwareSpecs;
  bool get isBusy => _isBusy;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin == true;
  bool get biometricVerifiedThisSession => _biometricVerifiedThisSession;

  Future<void> initialize() async {
    _isBusy = true;
    notifyListeners();
    try {
      await _authRepository.seedDefaultAccounts();
      _currentUser = await _authRepository.getCurrentSessionUser();
      _hardwareSpecs = await _hardwareService.getHardwareSpecs();
      if (isAdmin) {
        _users = await _authRepository.getAllUsers();
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> login({required String email, required String password}) async {
    _isBusy = true;
    notifyListeners();
    try {
      _currentUser = await _authRepository.login(email: email, password: password);
      await _hardwareService.vibrate('success');
      if (isAdmin) {
        _users = await _authRepository.getAllUsers();
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String address,
    String? avatarPath,
  }) async {
    _isBusy = true;
    notifyListeners();
    try {
      _currentUser = await _authRepository.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        address: address,
        avatarPath: avatarPath,
      );
      await _hardwareService.vibrate('success');
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> pickAndPersistImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 900,
      maxHeight: 900,
      imageQuality: 85,
    );
    if (picked == null) return null;

    final docsDir = await getApplicationDocumentsDirectory();
    final avatarsDir = Directory(p.join(docsDir.path, 'avatars'));
    if (!await avatarsDir.exists()) {
      await avatarsDir.create(recursive: true);
    }
    final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final savedFile = await File(picked.path).copy(p.join(avatarsDir.path, fileName));
    await _hardwareService.vibrate('light');
    return savedFile.path;
  }

  Future<void> updateAvatar(ImageSource source) async {
    final user = _currentUser;
    if (user == null) return;
    final path = await pickAndPersistImage(source);
    if (path == null) return;

    _currentUser = await _authRepository.updateProfile(
      user.copyWith(avatarPath: path),
    );
    notifyListeners();
  }

  Future<void> updateProfileInfo({
    required String name,
    required String phone,
    required String address,
  }) async {
    final user = _currentUser;
    if (user == null) return;
    _currentUser = await _authRepository.updateProfile(
      user.copyWith(name: name, phone: phone, address: address),
    );
    notifyListeners();
  }

  Future<bool> toggleBiometricLock(bool enable) async {
    final user = _currentUser;
    if (user == null) return false;
    if (enable) {
      final ok = await _hardwareService.authenticateBiometric(
        title: 'Activar seguridad biométrica',
        subtitle: 'Verifica tu huella o PIN para proteger tus compras',
      );
      if (!ok) return false;
    }
    _currentUser = await _authRepository.updateProfile(
      user.copyWith(biometricEnabled: enable),
    );
    notifyListeners();
    return true;
  }

  Future<bool> verifyBiometricChallenge({required String reason}) async {
    final ok = await _hardwareService.authenticateBiometric(
      title: 'HTMLStore Seguridad',
      subtitle: reason,
    );
    if (ok) {
      _biometricVerifiedThisSession = true;
      await _hardwareService.vibrate('medium');
      notifyListeners();
    }
    return ok;
  }

  Future<void> refreshUsersIfAdmin() async {
    if (!isAdmin) return;
    _users = await _authRepository.getAllUsers();
    notifyListeners();
  }

  Future<void> deleteCurrentAccount() async {
    final user = _currentUser;
    if (user == null) return;
    await _authRepository.deleteAccount(user.id);
    _currentUser = null;
    _users = const [];
    _biometricVerifiedThisSession = false;
    notifyListeners();
  }

  Future<void> logout() async {
    await _authRepository.logout();
    _currentUser = null;
    _users = const [];
    _biometricVerifiedThisSession = false;
    notifyListeners();
  }
}
