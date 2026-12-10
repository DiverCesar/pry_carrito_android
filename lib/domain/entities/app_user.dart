class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.role,
    this.avatarPath,
    this.biometricEnabled = false,
    this.offersSubscribed = true,
    this.authProvider = 'password',
    this.fcmToken,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String role; // 'customer' o 'admin'
  final String? avatarPath;
  final bool biometricEnabled;
  final bool offersSubscribed;
  final String authProvider; // 'password' o 'google.com'
  final String? fcmToken;
  final DateTime createdAt;

  bool get isAdmin => role == 'admin' || role == 'Admin';
  bool get isPasswordUser => authProvider == 'password';

  AppUser copyWith({
    String? name,
    String? phone,
    String? address,
    String? role,
    String? avatarPath,
    bool? biometricEnabled,
    bool? offersSubscribed,
    String? authProvider,
    String? fcmToken,
  }) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      email: email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      role: role ?? this.role,
      avatarPath: avatarPath ?? this.avatarPath,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
      offersSubscribed: offersSubscribed ?? this.offersSubscribed,
      authProvider: authProvider ?? this.authProvider,
      fcmToken: fcmToken ?? this.fcmToken,
      createdAt: createdAt,
    );
  }
}
