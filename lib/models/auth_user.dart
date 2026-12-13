/// Authenticated user profile persisted in MongoDB Cloud.
class AuthUser {
  final String id;
  final String name;
  final String? email;
  final String? phone;
  final bool emailVerified;
  final bool phoneVerified;
  final String lang;
  final String? avatar;
  final DateTime? createdAt;

  const AuthUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.lang = 'vi',
    this.avatar,
    this.createdAt,
  });

  /// Primary contact label displayed in Profile (email if set, otherwise phone).
  String get contactLabel {
    if (email != null && email!.isNotEmpty) return email!;
    if (phone != null && phone!.isNotEmpty) return phone!;
    return '';
  }

  AuthUser copyWith({
    String? name,
    String? email,
    String? phone,
    bool? emailVerified,
    bool? phoneVerified,
    String? lang,
    String? avatar,
  }) =>
      AuthUser(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        emailVerified: emailVerified ?? this.emailVerified,
        phoneVerified: phoneVerified ?? this.phoneVerified,
        lang: lang ?? this.lang,
        avatar: avatar ?? this.avatar,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'emailVerified': emailVerified,
        'phoneVerified': phoneVerified,
        'lang': lang,
        if (avatar != null && avatar!.isNotEmpty) 'avatar': avatar,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        emailVerified: (json['emailVerified'] as bool?) ?? false,
        phoneVerified: (json['phoneVerified'] as bool?) ?? false,
        lang: (json['lang'] as String?) ?? 'vi',
        avatar: json['avatar'] as String?,
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );
}
