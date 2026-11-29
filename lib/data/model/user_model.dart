class UserModel {
  final int? id;
  final String fullName;
  final String email;
  final String passwordHash;
  final String role; // 'runner' | 'photographer' | 'organizer'
  final String? profileImagePath;

  const UserModel({
    this.id,
    required this.fullName,
    required this.email,
    required this.passwordHash,
    required this.role,
    this.profileImagePath,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'password': passwordHash,
    'role': role,
    'profile_image_path': profileImagePath,
  };

  factory UserModel.fromMap(Map<String, dynamic> m) => UserModel(
    id: m['id'] as int?,
    fullName: m['full_name'] as String,
    email: m['email'] as String,
    passwordHash: m['password'] as String,
    role: m['role'] as String,
    profileImagePath: m['profile_image_path'] as String?,
  );
}

class UserRole {
  static const runner = 'runner';
  static const photographer = 'photographer';
  static const organizer = 'organizer';
}

/// Pengguna yang sedang login (disimpan di sesi).
class SessionUser {
  final String email;
  final String name;
  final String role;
  final String? profileImagePath;

  const SessionUser({
    required this.email,
    required this.name,
    required this.role,
    this.profileImagePath,
  });

  bool get isPhotographer => role == UserRole.photographer;
  bool get isOrganizer => role == UserRole.organizer;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}
