import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/services/biometric_service.dart';
import '../../core/services/fcm_service.dart';
import '../../core/services/haptic_helper.dart';
import '../../core/services/hardware_bridge_service.dart';
import '../../core/services/location_service.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required this._authRepository,
    required this._hardwareService,
    required this._biometricService,
    required this._locationService,
    this._fcmService,
  });

  final AuthRepository _authRepository;
  final HardwareBridgeService _hardwareService;
  final BiometricService _biometricService;
  final LocationService _locationService;
  final FcmService? _fcmService;
  final ImagePicker _imagePicker = ImagePicker();

  AppUser? _currentUser;
  List<AppUser> _users = const [];
  HardwareSpecs _hardwareSpecs = HardwareSpecs.fallback();
  bool _isBusy = false;
  StreamSubscription<String>? _tokenSub;

  AppUser? get currentUser => _currentUser;
  List<AppUser> get users => _users;
  HardwareSpecs get hardwareSpecs => _hardwareSpecs;
  bool get isBusy => _isBusy;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin == true;

  Future<void> initialize() async {
    _isBusy = true;
    notifyListeners();
    try {
      await _authRepository.seedDefaultAccounts();
      _currentUser = await _authRepository.getCurrentSessionUser();
      _hardwareSpecs = await _hardwareService.getHardwareSpecs();
      await _syncUserPushState();
      if (isAdmin) {
        _users = await _authRepository.getAllUsers();
      }
      _tokenSub ??= _fcmService?.tokenChanges.listen((token) {
        final user = _currentUser;
        if (user != null) {
          _currentUser = user.copyWith(fcmToken: token);
          _authRepository.updateFcmToken(user.id, token);
          notifyListeners();
        }
      });
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> _syncUserPushState() async {
    final user = _currentUser;
    final fcm = _fcmService;
    if (user == null || fcm == null) return;
    final token = fcm.currentToken;
    if (token != null && token.isNotEmpty) {
      await _authRepository.updateFcmToken(user.id, token);
      _currentUser = user.copyWith(fcmToken: token);
    }
    await fcm.syncOffersTopic(_currentUser!.offersSubscribed);
  }

  Future<void> login({required String email, required String password}) async {
    _isBusy = true;
    notifyListeners();
    try {
      _currentUser =
          await _authRepository.login(email: email, password: password);
      await _syncUserPushState();
      await HapticHelper.light();
      if (isAdmin) {
        _users = await _authRepository.getAllUsers();
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() async {
    _isBusy = true;
    notifyListeners();
    try {
      _currentUser = await _authRepository.signInWithGoogle();
      await _syncUserPushState();
      await HapticHelper.medium();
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
      await _syncUserPushState();
      await HapticHelper.medium();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _authRepository.sendPasswordResetEmail(email);
    await HapticHelper.selection();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _authRepository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    await HapticHelper.medium();
  }

  Future<LocationAddressResult> fetchCurrentGpsAddress() async {
    await HapticHelper.selection();
    return _locationService.getCurrentAddress();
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
    final mediaDir = Directory(p.join(docsDir.path, 'media'));
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }
    final fileName = 'img_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final savedFile =
        await File(picked.path).copy(p.join(mediaDir.path, fileName));
    await HapticHelper.selection();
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

  Future<bool> toggleOffersSubscription(bool subscribed) async {
    final user = _currentUser;
    if (user == null) return false;
    final ok = await (_fcmService?.syncOffersTopic(subscribed) ?? Future.value(true));
    if (!ok) return false;
    _currentUser = await _authRepository.updateProfile(
      user.copyWith(offersSubscribed: subscribed),
    );
    await HapticHelper.selection();
    notifyListeners();
    return true;
  }

  Future<bool> toggleBiometricLock(bool enable) async {
    final user = _currentUser;
    if (user == null) return false;
    if (enable) {
      final ok = await _biometricService.authenticate(
        title: 'Confirmación biométrica',
        subtitle: 'Activa tu huella o rostro para confirmar compras',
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
    final ok = await _biometricService.authenticate(
      title: 'Confirmación de seguridad',
      subtitle: reason,
    );
    if (ok) {
      await HapticHelper.medium();
    }
    return ok;
  }

  Future<void> refreshUsersIfAdmin() async {
    if (!isAdmin) return;
    _users = await _authRepository.getAllUsers();
    notifyListeners();
  }

  Future<void> deleteCurrentAccount({String? currentPassword}) async {
    final user = _currentUser;
    if (user == null) return;
    await _authRepository.deleteAccount(user.id, currentPassword: currentPassword);
    _currentUser = null;
    _users = const [];
    notifyListeners();
  }

  Future<void> logout() async {
    await _authRepository.logout();
    _currentUser = null;
    _users = const [];
    notifyListeners();
  }

  @override
  void dispose() {
    _tokenSub?.cancel();
    super.dispose();
  }
}
