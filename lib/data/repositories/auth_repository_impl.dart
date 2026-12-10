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
        'createdAt': DateTime.now().toIso8601String(),
      });
    }

    final existingDemo = await _dbService.findUserByEmail('cliente@htmlstore.ec');
    if (existingDemo == null) {
      final salt = PasswordHasher.generateSalt();
      await _dbService.upsertUser({
        'id': 'usr_cliente_01',
        'name': 'César Galarza',
        'email': 'cliente@htmlstore.ec',
        'phone': '0987654321',
        'address': 'Sangolquí, Campus ESPE',
        'role': 'customer',
        'passwordHash': PasswordHasher.hashPassword('Cliente#2026', salt),
        'salt': salt,
        'avatarPath': null,
        'biometricEnabled': false,
        'createdAt': DateTime.now().toIso8601String(),
      });
    }
  }

  @override
  Future<AppUser?> getCurrentSessionUser() async {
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
      'role': 'customer', // Nunca auto-eleva privilegios desde el formulario
      'passwordHash': hash,
      'salt': salt,
      'avatarPath': avatarPath,
      'biometricEnabled': false,
      'createdAt': now.toIso8601String(),
    };

    await _dbService.upsertUser(row);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, cleanEmail);

    return _mapRowToUser(row);
  }

  @override
  Future<AppUser> updateProfile(AppUser user) async {
    final existing = await _dbService.findUserByEmail(user.email);
    if (existing == null) {
      throw const AuthException('Usuario no encontrado.');
    }
    final updated = Map<String, dynamic>.from(existing);
    updated['name'] = user.name.trim();
    updated['phone'] = user.phone.trim();
    updated['address'] = user.address.trim();
    updated['avatarPath'] = user.avatarPath;
    updated['biometricEnabled'] = user.biometricEnabled;
    await _dbService.upsertUser(updated);
    return _mapRowToUser(updated);
  }

  @override
  Future<void> deleteAccount(String userId) async {
    await _dbService.deleteUser(userId);
    await logout();
  }

  @override
  Future<void> logout() async {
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
      createdAt: DateTime.tryParse(row['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
