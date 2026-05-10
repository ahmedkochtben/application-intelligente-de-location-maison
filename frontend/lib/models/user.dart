class User {
  final String id;
  final String firstname;
  final String lastname;
  final String role;
  final String? token;

  User({required this.id, required this.firstname, required this.lastname, required this.role, this.token});

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] ?? json['_id'],
      firstname: json['firstname'],
      lastname: json['lastname'],
      role: json['role'] ?? 'client',
      token: json['token'],
    );
  }
}
