/// Models for the Admin Management & Testing Dashboard.
class AdminStats {
  final int totalUsers;
  final int verifiedUsers;
  final int adminUsers;
  final int newUsersToday;
  final int totalCheckIns;
  final int todayCheckIns;
  final int avgScoreAll;
  final int avgScoreToday;
  final int totalConversations;
  final int totalFriendships;
  final int totalPetGroups;
  final int totalEncouragements;

  const AdminStats({
    this.totalUsers = 0,
    this.verifiedUsers = 0,
    this.adminUsers = 0,
    this.newUsersToday = 0,
    this.totalCheckIns = 0,
    this.todayCheckIns = 0,
    this.avgScoreAll = 0,
    this.avgScoreToday = 0,
    this.totalConversations = 0,
    this.totalFriendships = 0,
    this.totalPetGroups = 0,
    this.totalEncouragements = 0,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) => AdminStats(
        totalUsers: (json['totalUsers'] as num?)?.toInt() ?? 0,
        verifiedUsers: (json['verifiedUsers'] as num?)?.toInt() ?? 0,
        adminUsers: (json['adminUsers'] as num?)?.toInt() ?? 0,
        newUsersToday: (json['newUsersToday'] as num?)?.toInt() ?? 0,
        totalCheckIns: (json['totalCheckIns'] as num?)?.toInt() ?? 0,
        todayCheckIns: (json['todayCheckIns'] as num?)?.toInt() ?? 0,
        avgScoreAll: (json['avgScoreAll'] as num?)?.toInt() ?? 0,
        avgScoreToday: (json['avgScoreToday'] as num?)?.toInt() ?? 0,
        totalConversations: (json['totalConversations'] as num?)?.toInt() ?? 0,
        totalFriendships: (json['totalFriendships'] as num?)?.toInt() ?? 0,
        totalPetGroups: (json['totalPetGroups'] as num?)?.toInt() ?? 0,
        totalEncouragements:
            (json['totalEncouragements'] as num?)?.toInt() ?? 0,
      );
}

class AdminAuraDistribution {
  final int under200;
  final int tier200;
  final int tier350;
  final int tier500;
  final int tier700;
  final int tier1000;

  const AdminAuraDistribution({
    this.under200 = 0,
    this.tier200 = 0,
    this.tier350 = 0,
    this.tier500 = 0,
    this.tier700 = 0,
    this.tier1000 = 0,
  });

  factory AdminAuraDistribution.fromJson(Map<String, dynamic> json) =>
      AdminAuraDistribution(
        under200: (json['under200'] as num?)?.toInt() ?? 0,
        tier200: (json['tier200'] as num?)?.toInt() ?? 0,
        tier350: (json['tier350'] as num?)?.toInt() ?? 0,
        tier500: (json['tier500'] as num?)?.toInt() ?? 0,
        tier700: (json['tier700'] as num?)?.toInt() ?? 0,
        tier1000: (json['tier1000'] as num?)?.toInt() ?? 0,
      );
}

class AdminUserRow {
  final String id;
  final String username;
  final String fullName;
  final String? email;
  final String? phone;
  final String role;
  final bool emailVerified;
  final bool phoneVerified;
  final String friendCode;
  final String avatar;
  final int totalCheckIns;
  final int? todayAverageScore;
  final int? latestScore;
  final int? bestScore;
  final DateTime? createdAt;

  const AdminUserRow({
    required this.id,
    required this.username,
    required this.fullName,
    this.email,
    this.phone,
    this.role = 'user',
    this.emailVerified = false,
    this.phoneVerified = false,
    this.friendCode = '',
    this.avatar = '',
    this.totalCheckIns = 0,
    this.todayAverageScore,
    this.latestScore,
    this.bestScore,
    this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  int? get displayScore => todayAverageScore ?? latestScore;

  factory AdminUserRow.fromJson(Map<String, dynamic> json) => AdminUserRow(
        id: (json['id'] as String?) ?? '',
        username: ((json['username'] as String?) ??
                (json['name'] as String?) ??
                '')
            .trim(),
        fullName: ((json['fullName'] as String?) ??
                (json['name'] as String?) ??
                '')
            .trim(),
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        role: (json['role'] as String?) == 'admin' ? 'admin' : 'user',
        emailVerified: (json['emailVerified'] as bool?) ?? false,
        phoneVerified: (json['phoneVerified'] as bool?) ?? false,
        friendCode: (json['friendCode'] as String?) ?? '',
        avatar: (json['avatar'] as String?) ?? '',
        totalCheckIns: (json['totalCheckIns'] as num?)?.toInt() ?? 0,
        todayAverageScore: (json['todayAverageScore'] as num?)?.toInt(),
        latestScore: (json['latestScore'] as num?)?.toInt(),
        bestScore: (json['bestScore'] as num?)?.toInt(),
        createdAt: json['createdAt'] != null
            ? DateTime.tryParse(json['createdAt'] as String)
            : null,
      );
}

class AdminPetGroupRow {
  final String id;
  final String name;
  final int xp;
  final int memberCount;
  final int dualFedDays;
  final List<String> members;

  const AdminPetGroupRow({
    required this.id,
    required this.name,
    this.xp = 0,
    this.memberCount = 0,
    this.dualFedDays = 0,
    this.members = const [],
  });

  factory AdminPetGroupRow.fromJson(Map<String, dynamic> json) =>
      AdminPetGroupRow(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Mầm Nắng',
        xp: (json['xp'] as num?)?.toInt() ?? 0,
        memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
        dualFedDays: (json['dualFedDays'] as num?)?.toInt() ?? 0,
        members: ((json['members'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class AdminOverview {
  final AdminStats stats;
  final AdminAuraDistribution auraDistribution;
  final List<AdminUserRow> users;
  final List<AdminPetGroupRow> petGroups;

  const AdminOverview({
    this.stats = const AdminStats(),
    this.auraDistribution = const AdminAuraDistribution(),
    this.users = const [],
    this.petGroups = const [],
  });

  factory AdminOverview.fromJson(Map<String, dynamic> json) => AdminOverview(
        stats: json['stats'] is Map<String, dynamic>
            ? AdminStats.fromJson(json['stats'] as Map<String, dynamic>)
            : const AdminStats(),
        auraDistribution: json['auraDistribution'] is Map<String, dynamic>
            ? AdminAuraDistribution.fromJson(
                json['auraDistribution'] as Map<String, dynamic>)
            : const AdminAuraDistribution(),
        users: ((json['users'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AdminUserRow.fromJson)
            .toList(),
        petGroups: ((json['petGroups'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AdminPetGroupRow.fromJson)
            .toList(),
      );
}
