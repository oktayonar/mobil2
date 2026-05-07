class UserModel {
  final int? id;
  final String username;
  final String email;
  final String password;
  final String? fullName;
  final String? createdAt;

  UserModel({
    this.id,
    required this.username,
    required this.email,
    required this.password,
    this.fullName,
    this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'password': password,
      'full_name': fullName,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'],
      username: map['username'],
      email: map['email'],
      password: map['password'],
      fullName: map['full_name'],
      createdAt: map['created_at'],
    );
  }
}
