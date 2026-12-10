import '../entities/app_user.dart';

abstract class AuthRepository {
  Future<void> seedDefaultAccounts();

  Future<AppUser?> getCurrentSessionUser();

  Future<AppUser> login({required String email, required String password});

  Future<AppUser> signInWithGoogle();

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String address,
    String? avatarPath,
  });

  Future<void> sendPasswordResetEmail(String email);

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> updateFcmToken(String userId, String token);

  Future<AppUser> updateProfile(AppUser user);

  Future<void> deleteAccount(String userId, {String? currentPassword});

  Future<void> logout();

  Future<List<AppUser>> getAllUsers();
}
