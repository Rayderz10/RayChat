class User {
  final String id;
  final String email;
  final String username;
  final String? avatarUrl;

  User({required this.id, required this.email, required this.username, this.avatarUrl});

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as String,
      email: json['email'] as String,
      username: json['username'] as String,
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}
