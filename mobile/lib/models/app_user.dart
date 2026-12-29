class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.token,
  });

  final String id;
  final String username;
  final String displayName;
  final String role;
  final String token;

  bool get isTeacher => role == 'teacher';

  factory AppUser.fromLoginJson(Map<String, dynamic> json) {
    final user = Map<String, dynamic>.from(json['user'] as Map);
    return AppUser(
      id: user['id'] as String,
      username: user['username'] as String,
      displayName: user['displayName'] as String,
      role: user['role'] as String,
      token: json['token'] as String,
    );
  }
}
