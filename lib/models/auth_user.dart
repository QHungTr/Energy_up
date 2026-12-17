/// Authenticated user profile persisted in MongoDB Cloud.
class AuthUser {
  final String id;
  final String name;
  final String username;
  final String fullName;
  final String? firstName;
  final String role; // 'user' | 'admin'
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
    this.username = '',
    this.fullName = '',
    this.firstName,
    this.role = 'user',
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

  bool get isAdmin => role == 'admin';

  /// Effective Username shown in cheers/comforts and quick mentions.
  String get displayUsername {
    if (username.trim().isNotEmpty) return username.trim();
    if (firstName != null && firstName!.trim().isNotEmpty) {
      return firstName!.trim();
    }
    return name.trim();
  }

  /// Effective Full name displayed on profiles and account cards.
  String get displayFullName {
    if (fullName.trim().isNotEmpty) return fullName.trim();
    return name.trim();
  }

  /// Preferred name used when friends cheer or comfort this user:
  /// ALWAYS uses Username (never exposes Full name when Username exists).
  String get preferredCallName => displayUsername;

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

  /// Primary contact label displayed in Profile (email if set, otherwise phone).
  String get contactLabel {
    if (email != null && email!.isNotEmpty) return email!;
    if (phone != null && phone!.isNotEmpty) return phone!;
    return '';
  }

  AuthUser copyWith({
    String? name,
    String? username,
    String? fullName,
    String? firstName,
    String? role,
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
        username: username ?? this.username,
        fullName: fullName ?? this.fullName,
        firstName: firstName ?? this.firstName,
        role: role ?? this.role,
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
        'name': displayFullName,
        'fullName': displayFullName,
        'username': displayUsername,
        if (firstName != null && firstName!.trim().isNotEmpty)
          'firstName': firstName!.trim(),
        'role': role,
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

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final rawName = ((json['name'] as String?) ?? '').trim();
    final rawFull = ((json['fullName'] as String?) ?? rawName).trim();
    final rawFirst = (json['firstName'] as String?)?.trim();
    final rawUser = ((json['username'] as String?) ??
            ((rawFirst != null && rawFirst.isNotEmpty) ? rawFirst : rawName))
        .trim();
    return AuthUser(
      id: json['id'] as String,
      name: rawFull.isNotEmpty ? rawFull : rawName,
      fullName: rawFull.isNotEmpty ? rawFull : rawName,
      username: rawUser,
      firstName: rawFirst,
      role: (json['role'] as String?) == 'admin' ? 'admin' : 'user',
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
}
