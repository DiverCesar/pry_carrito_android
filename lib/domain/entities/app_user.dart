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
  final DateTime createdAt;

  bool get isAdmin => role == 'admin';

  AppUser copyWith({
    String? name,
    String? phone,
    String? address,
    String? role,
    String? avatarPath,
    bool? biometricEnabled,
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
      createdAt: createdAt,
    );
  }
}
