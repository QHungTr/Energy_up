/// Authenticated user profile persisted in MongoDB Cloud.
class AuthUser {
  final String id;
  final String name;
  final String? firstName;
  final String? email;
  final String? phone;
  final bool emailVerified;
  final bool phoneVerified;
  final String lang;
  final String? avatar;
  final String? friendCode;
  final bool shareScore;
  final DateTime? createdAt;

  const AuthUser({
    required this.id,
    required this.name,
    this.firstName,
    this.email,
    this.phone,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.lang = 'vi',
    this.avatar,
    this.friendCode,
    this.shareScore = true,
    this.createdAt,
  });

  /// Shareable friend code (EU-XXXXXX) shown on the Friends tab.
  String get shareFriendCode {
    if (friendCode != null && friendCode!.trim().isNotEmpty) {
      return friendCode!.trim().toUpperCase();
    }
    final clean = id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    if (clean.isEmpty) return 'EU-GUEST1';
    final suffix = clean.length >= 6
        ? clean.substring(clean.length - 6)
        : clean.padLeft(6, '0');
    return 'EU-${suffix.toUpperCase()}';
  }

  /// Preferred name used when friends cheer or comfort this user:
  /// uses declared [firstName] when present, otherwise the full [name].
  String get preferredCallName {
    final f = (firstName ?? '').trim();
    if (f.isNotEmpty) return f;
    return name.trim();
  }

  /// Primary contact label displayed in Profile (email if set, otherwise phone).
  String get contactLabel {
    if (email != null && email!.isNotEmpty) return email!;
    if (phone != null && phone!.isNotEmpty) return phone!;
    return '';
  }

  AuthUser copyWith({
    String? name,
    String? firstName,
    String? email,
    String? phone,
    bool? emailVerified,
    bool? phoneVerified,
    String? lang,
    String? avatar,
    String? friendCode,
    bool? shareScore,
  }) =>
      AuthUser(
        id: id,
        name: name ?? this.name,
        firstName: firstName ?? this.firstName,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        emailVerified: emailVerified ?? this.emailVerified,
        phoneVerified: phoneVerified ?? this.phoneVerified,
        lang: lang ?? this.lang,
        avatar: avatar ?? this.avatar,
        friendCode: friendCode ?? this.friendCode,
        shareScore: shareScore ?? this.shareScore,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (firstName != null && firstName!.trim().isNotEmpty)
          'firstName': firstName!.trim(),
        'email': email,
        'phone': phone,
        'emailVerified': emailVerified,
        'phoneVerified': phoneVerified,
        'lang': lang,
        if (avatar != null && avatar!.isNotEmpty) 'avatar': avatar,
        if (friendCode != null && friendCode!.isNotEmpty)
          'friendCode': friendCode,
        'shareScore': shareScore,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: json['id'] as String,
        name: json['name'] as String,
        firstName: (json['firstName'] as String?)?.trim(),
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        emailVerified: (json['emailVerified'] as bool?) ?? false,
        phoneVerified: (json['phoneVerified'] as bool?) ?? false,
        lang: (json['lang'] as String?) ?? 'vi',
        avatar: json['avatar'] as String?,
        friendCode: json['friendCode'] as String?,
        shareScore: (json['shareScore'] as bool?) ?? true,
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );
}
