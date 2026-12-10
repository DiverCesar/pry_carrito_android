import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/services/local_db_service.dart';
import '../../core/utils/password_hasher.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this._dbService});

  final LocalDbService _dbService;
  static const _sessionKey = 'htmlstore_active_user_email';
  static const _uuid = Uuid();
  bool _googleInitialized = false;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await GoogleSignIn.instance.initialize();
    _googleInitialized = true;
  }

  String? _validHttpUrl(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('https://') || raw.startsWith('http://')) {
      return raw.length <= 500 ? raw : raw.substring(0, 500);
    }
    return null;
  }

  String _mapAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Correo o contraseña incorrectos.',
      'invalid-email' => 'Ingresa un correo electrónico válido.',
      'email-already-in-use' => 'Ya existe una cuenta registrada con ese correo.',
      'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
      'requires-recent-login' =>
        'Por seguridad, vuelve a iniciar sesión antes de completar esta acción.',
      'too-many-requests' =>
        'Demasiados intentos. Espera unos minutos e intenta otra vez.',
      'network-request-failed' =>
        'No se pudo conectar con Firebase Auth. Verifica tu conexión.',
      _ => e.message ?? 'No se pudo completar la autenticación.',
    };
  }

  @override
  Future<void> seedDefaultAccounts() async {
    final existingAdmin = await _dbService.findUserByEmail('admin@htmlstore.ec');
    if (existingAdmin == null) {
      final salt = PasswordHasher.generateSalt();
      await _dbService.upsertUser({
        'id': 'usr_admin_01',
        'name': 'Administrador HTMLStore',
        'email': 'admin@htmlstore.ec',
        'phone': '0991234567',
        'address': 'Quito, Av. Amazonas & Naciones Unidas',
        'role': 'admin',
        'passwordHash': PasswordHasher.hashPassword('Admin#2026', salt),
        'salt': salt,
        'avatarPath': null,
        'biometricEnabled': false,
        'offersSubscribed': true,
        'authProvider': 'password',
        'createdAt': DateTime.now().toIso8601String(),
      });
    }
  }

  @override
  Future<AppUser?> getCurrentSessionUser() async {
    if (_firebaseReady) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        return _syncFirebaseUser(fbUser);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_sessionKey);
    if (email == null || email.isEmpty) return null;
    final row = await _dbService.findUserByEmail(email);
    if (row == null) return null;
    return _mapRowToUser(row);
  }

  @override
  Future<AppUser> login({required String email, required String password}) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      throw const AuthException('Ingresa tu correo y contraseña.');
    }

    if (_firebaseReady) {
      try {
        final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser == null) {
          throw const AuthException('No se pudo obtener la sesión de Firebase.');
        }
        return await _syncFirebaseUser(fbUser);
      } on FirebaseAuthException catch (e) {
        throw AuthException(_mapAuthError(e));
      }
    }

    final row = await _dbService.findUserByEmail(normalizedEmail);
    if (row == null) {
      throw const AuthException('Correo o contraseña incorrectos.');
    }
    final salt = row['salt'] as String? ?? '';
    final expectedHash = row['passwordHash'] as String? ?? '';
    if (!PasswordHasher.verifyPassword(password, salt, expectedHash)) {
      throw const AuthException('Correo o contraseña incorrectos.');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, normalizedEmail);
    return _mapRowToUser(row);
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    if (!_firebaseReady) {
      throw const AuthException(
        'Firebase aún no está inicializado para iniciar con Google.',
      );
    }

    try {
      await _ensureGoogleInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          'Google no devolvió un token de identidad válido.',
        );
      }

      String? accessToken;
      try {
        final authz = await account.authorizationClient
            .authorizationForScopes(const ['email', 'profile']);
        accessToken = authz?.accessToken;
      } catch (_) {}

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: accessToken,
      );
      final userCred =
          await FirebaseAuth.instance.signInWithCredential(credential);
      final fbUser = userCred.user;
      if (fbUser == null) {
        throw const AuthException('No se pudo iniciar sesión con Google.');
      }

      return await _syncFirebaseUser(
        fbUser,
        fallbackName: account.displayName,
        fallbackPhotoUrl: account.photoUrl,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthException('Inicio de sesión con Google cancelado.');
      }
      throw AuthException(
        'Error de Google OAuth (${e.code.name}): ${e.description ?? "verifica SHA-1 y proveedor Google en Firebase."}',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    }
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String address,
    String? avatarPath,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    if (cleanName.isEmpty || cleanEmail.isEmpty || password.length < 6) {
      throw const ValidationException(
        'Nombre, correo válido y contraseña de mínimo 6 caracteres son obligatorios.',
      );
    }

    if (_firebaseReady) {
      try {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser == null) {
          throw const AuthException('No se pudo crear la cuenta en Firebase.');
        }
        await fbUser.updateDisplayName(cleanName);
        return await _syncFirebaseUser(
          fbUser,
          fallbackName: cleanName,
          initialPhone: phone.trim(),
          initialAddress: address.trim(),
          localAvatarPath: avatarPath,
        );
      } on FirebaseAuthException catch (e) {
        throw AuthException(_mapAuthError(e));
      }
    }

    final existing = await _dbService.findUserByEmail(cleanEmail);
    if (existing != null) {
      throw const AuthException('Ya existe una cuenta registrada con ese correo.');
    }

    final salt = PasswordHasher.generateSalt();
    final hash = PasswordHasher.hashPassword(password, salt);
    final now = DateTime.now();
    final id = 'usr_${_uuid.v4().substring(0, 8)}';

    final row = {
      'id': id,
      'name': cleanName,
      'email': cleanEmail,
      'phone': phone.trim(),
      'address': address.trim(),
      'role': 'customer',
      'passwordHash': hash,
      'salt': salt,
      'avatarPath': avatarPath,
      'biometricEnabled': false,
      'offersSubscribed': true,
      'authProvider': 'password',
      'createdAt': now.toIso8601String(),
    };

    await _dbService.upsertUser(row);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, cleanEmail);
    return _mapRowToUser(row);
  }

  Future<AppUser> _syncFirebaseUser(
    User fbUser, {
    String? fallbackName,
    String? fallbackPhotoUrl,
    String? initialPhone,
    String? initialAddress,
    String? localAvatarPath,
  }) async {
    final uid = fbUser.uid;
    final email = (fbUser.email ?? '').trim().toLowerCase();
    final providerId = fbUser.providerData.any((p) => p.providerId == 'google.com')
        ? 'google.com'
        : 'password';
    final existingLocal = email.isEmpty ? null : await _dbService.findUserByEmail(email);
    final docRef = FirebaseFirestore.instance.collection('users').doc(uid);

    Map<String, dynamic>? remoteData;
    try {
      final snap = await docRef.get();
      if (snap.exists) {
        remoteData = snap.data();
      }
    } catch (e) {
      debugPrint('[Firestore] Read user fallback: $e');
    }

    final resolvedName = (remoteData?['name'] as String?) ??
        (remoteData?['nombre'] as String?) ??
        (fbUser.displayName?.isNotEmpty == true ? fbUser.displayName : null) ??
        (fallbackName?.isNotEmpty == true ? fallbackName : null) ??
        (email.isNotEmpty ? email.split('@').first : 'Usuario HTMLStore');

    final resolvedRole = ((remoteData?['role'] as String?) ??
            (remoteData?['rol'] as String?) ??
            'customer') ==
        'admin'
        ? 'admin'
        : 'customer';

    final resolvedPhone =
        initialPhone ?? (remoteData?['phone'] as String?) ?? (remoteData?['telefono'] as String?) ?? '';
    final resolvedAddress =
        initialAddress ?? (remoteData?['address'] as String?) ?? (remoteData?['direccion'] as String?) ?? '';
    final remotePhoto = _validHttpUrl(
      (remoteData?['photoUrl'] as String?) ??
          (remoteData?['avatarUrl'] as String?) ??
          fbUser.photoURL ??
          fallbackPhotoUrl,
    );
    final resolvedAvatar = localAvatarPath ??
        (existingLocal?['avatarPath'] as String?) ??
        remotePhoto;
    final offersSubscribed =
        remoteData?['offersSubscribed'] is bool ? remoteData!['offersSubscribed'] as bool : true;
    final biometricEnabled =
        remoteData?['biometricEnabled'] is bool
            ? remoteData!['biometricEnabled'] as bool
            : (existingLocal?['biometricEnabled'] == true);
    final fcmToken = remoteData?['fcmToken'] as String?;

    final now = DateTime.now();
    final createdAt = _parseTimestamp(remoteData?['createdAt']) ?? now;

    if (remoteData == null) {
      final payload = <String, dynamic>{
        'uid': uid,
        'name': resolvedName,
        'nombre': resolvedName,
        'email': email,
        'phone': resolvedPhone,
        'telefono': resolvedPhone,
        'address': resolvedAddress,
        'direccion': resolvedAddress,
        'role': 'customer',
        'rol': 'cliente',
        'avatarUrl': ?remotePhoto,
        'photoUrl': ?remotePhoto,
        if (fcmToken != null && fcmToken.isNotEmpty) 'fcmToken': fcmToken,
        'offersSubscribed': offersSubscribed,
        'biometricEnabled': biometricEnabled,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      try {
        await docRef.set(payload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[Firestore] Write new user warning: $e');
      }
    } else {
      final patch = <String, dynamic>{
        'photoUrl': ?remotePhoto,
        'avatarUrl': ?remotePhoto,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      try {
        await docRef.set(patch, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[Firestore] Touch user warning: $e');
      }
    }

    final localRow = {
      'id': uid,
      'name': resolvedName,
      'email': email,
      'phone': resolvedPhone,
      'address': resolvedAddress,
      'role': resolvedRole,
      'passwordHash': existingLocal?['passwordHash'] ?? 'firebase_auth',
      'salt': existingLocal?['salt'] ?? '',
      'avatarPath': resolvedAvatar,
      'biometricEnabled': biometricEnabled,
      'offersSubscribed': offersSubscribed,
      'authProvider': providerId,
      'fcmToken': fcmToken,
      'createdAt': createdAt.toIso8601String(),
    };
    await _dbService.upsertUser(localRow);
    final prefs = await SharedPreferences.getInstance();
    if (email.isNotEmpty) {
      await prefs.setString(_sessionKey, email);
    }

    return AppUser(
      id: uid,
      name: resolvedName,
      email: email,
      phone: resolvedPhone,
      address: resolvedAddress,
      role: resolvedRole,
      avatarPath: resolvedAvatar,
      biometricEnabled: biometricEnabled,
      offersSubscribed: offersSubscribed,
      authProvider: providerId,
      fcmToken: fcmToken,
      createdAt: createdAt,
    );
  }

  DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw const ValidationException('Ingresa un correo electrónico válido.');
    }
    if (!_firebaseReady) {
      throw const AuthException('Firebase no está disponible en modo local.');
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: cleanEmail);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const ValidationException(
        'La nueva contraseña debe tener al menos 6 caracteres.',
      );
    }
    if (!_firebaseReady) {
      throw const AuthException('Requiere conexión activa a Firebase Auth.');
    }
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const AuthException('No hay una sesión activa.');
    }
    try {
      final cred = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e));
    }
  }

  @override
  Future<void> updateFcmToken(String userId, String token) async {
    if (userId.isEmpty || token.isEmpty || !_firebaseReady) return;
    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser == null || fbUser.uid != userId) return;

    try {
      final fs = FirebaseFirestore.instance;
      await fs.collection('users').doc(userId).set({
        'fcmToken': token,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await fs.collection('deviceTokens').doc('${userId}_android').set({
        'userId': userId,
        'token': token,
        'platform': 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[FCM] updateFcmToken error: $e');
    }
  }

  @override
  Future<AppUser> updateProfile(AppUser user) async {
    final existing = await _dbService.findUserByEmail(user.email);
    final updated = Map<String, dynamic>.from(existing ?? {});
    updated['id'] = user.id;
    updated['name'] = user.name.trim();
    updated['email'] = user.email.trim().toLowerCase();
    updated['phone'] = user.phone.trim();
    updated['address'] = user.address.trim();
    updated['role'] = user.role;
    updated['avatarPath'] = user.avatarPath;
    updated['biometricEnabled'] = user.biometricEnabled;
    updated['offersSubscribed'] = user.offersSubscribed;
    updated['authProvider'] = user.authProvider;
    updated['fcmToken'] = user.fcmToken;
    updated['createdAt'] = user.createdAt.toIso8601String();
    await _dbService.upsertUser(updated);

    if (_firebaseReady && FirebaseAuth.instance.currentUser?.uid == user.id) {
      final remotePhoto = _validHttpUrl(user.avatarPath);
      final fsPayload = <String, dynamic>{
        'name': user.name.trim(),
        'nombre': user.name.trim(),
        'phone': user.phone.trim(),
        'telefono': user.phone.trim(),
        'address': user.address.trim(),
        'direccion': user.address.trim(),
        'offersSubscribed': user.offersSubscribed,
        'biometricEnabled': user.biometricEnabled,
        'photoUrl': ?remotePhoto,
        'avatarUrl': ?remotePhoto,
        if (user.fcmToken != null && user.fcmToken!.isNotEmpty)
          'fcmToken': user.fcmToken,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.id)
            .set(fsPayload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[Firestore] updateProfile sync warning: $e');
      }
    }

    return user;
  }

  @override
  Future<void> deleteAccount(String userId, {String? currentPassword}) async {
    if (_firebaseReady) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null && fbUser.uid == userId) {
        try {
          if (currentPassword != null &&
              currentPassword.isNotEmpty &&
              fbUser.email != null) {
            await fbUser.reauthenticateWithCredential(
              EmailAuthProvider.credential(
                email: fbUser.email!,
                password: currentPassword,
              ),
            );
          }
          await FirebaseFirestore.instance.collection('users').doc(userId).delete();
          await fbUser.delete();
        } on FirebaseAuthException catch (e) {
          throw AuthException(_mapAuthError(e));
        }
      }
    }
    await _dbService.deleteUser(userId);
    await logout();
  }

  @override
  Future<void> logout() async {
    if (_firebaseReady) {
      try {
        await FirebaseAuth.instance.signOut();
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }

  @override
  Future<List<AppUser>> getAllUsers() async {
    final rows = await _dbService.getUsers();
    return rows.map(_mapRowToUser).toList();
  }

  AppUser _mapRowToUser(Map<String, dynamic> row) {
    return AppUser(
      id: row['id'] as String? ?? '',
      name: row['name'] as String? ?? '',
      email: row['email'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      address: row['address'] as String? ?? '',
      role: row['role'] as String? ?? 'customer',
      avatarPath: row['avatarPath'] as String?,
      biometricEnabled: row['biometricEnabled'] == true,
      offersSubscribed:
          row['offersSubscribed'] is bool ? row['offersSubscribed'] as bool : true,
      authProvider: row['authProvider'] as String? ?? 'password',
      fcmToken: row['fcmToken'] as String?,
      createdAt: DateTime.tryParse(row['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
