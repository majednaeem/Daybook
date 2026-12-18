/// The signed-in user, as returned by the backend.
class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.language,
  });

  final String id;
  final String name;
  final String email;
  final String language; // 'en' or 'bn'

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        language: json['language'] as String,
      );
}
