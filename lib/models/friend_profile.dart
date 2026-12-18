/// Shared virtual Energy Pet co-raised by two friends.
/// Grows honestly only when BOTH friends achieve check-in scores >= 220.
class SharedEnergyPet {
  final String name;
  final int xp;
  final int level;
  final String stage; // 'egg' | 'sprout' | 'fox' | 'guardian' | 'phoenix'
  final String stageVi;
  final String stageEn;
  final int nextLevelXp;
  final double progress;
  final int dualFedDays;
  final int streakDays;
  final int bestStreak;
  final int nextStreakDays;
  final int streakBonusXp;
  final int baseDailyXp;
  final int nextMilestoneDays;
  final int nextMilestoneBonusXp;
  final int totalFeedCount;
  final String lastDualFedDate;
  final bool fedToday;
  final int minRequiredScore;
  final int? myScore;
  final int? friendScore;
  final bool myQualified220;
  final bool friendQualified220;
  final bool bothQualified220;
  final String honestStatus;
  final int dailyPotentialXp;

  const SharedEnergyPet({
    this.name = 'Mầm Nắng',
    this.xp = 0,
    this.level = 1,
    this.stage = 'egg',
    this.stageVi = 'Trứng Ánh Sáng',
    this.stageEn = 'Luminous Egg',
    this.nextLevelXp = 100,
    this.progress = 0.0,
    this.dualFedDays = 0,
    this.streakDays = 0,
    this.bestStreak = 0,
    this.nextStreakDays = 1,
    this.streakBonusXp = 0,
    this.baseDailyXp = 0,
    this.nextMilestoneDays = 3,
    this.nextMilestoneBonusXp = 10,
    this.totalFeedCount = 0,
    this.lastDualFedDate = '',
    this.fedToday = false,
    this.minRequiredScore = 220,
    this.myScore,
    this.friendScore,
    this.myQualified220 = false,
    this.friendQualified220 = false,
    this.bothQualified220 = false,
    this.honestStatus = 'BOTH_NEED_220',
    this.dailyPotentialXp = 0,
  });

  factory SharedEnergyPet.fromJson(Map<String, dynamic> json) =>
      SharedEnergyPet(
        name: (json['name'] as String?)?.trim().isNotEmpty == true
            ? (json['name'] as String).trim()
            : 'Mầm Nắng',
        xp: (json['xp'] as num?)?.toInt() ?? 0,
        level: (json['level'] as num?)?.toInt() ?? 1,
        stage: (json['stage'] as String?) ?? 'egg',
        stageVi: (json['stageVi'] as String?) ?? 'Trứng Ánh Sáng',
        stageEn: (json['stageEn'] as String?) ?? 'Luminous Egg',
        nextLevelXp: (json['nextLevelXp'] as num?)?.toInt() ?? 100,
        progress: (json['progress'] as num?)?.toDouble() ?? 0.0,
        dualFedDays: (json['dualFedDays'] as num?)?.toInt() ?? 0,
        streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
        bestStreak: (json['bestStreak'] as num?)?.toInt() ?? 0,
        nextStreakDays: (json['nextStreakDays'] as num?)?.toInt() ?? 1,
        streakBonusXp: (json['streakBonusXp'] as num?)?.toInt() ?? 0,
        baseDailyXp: (json['baseDailyXp'] as num?)?.toInt() ?? 0,
        nextMilestoneDays: (json['nextMilestoneDays'] as num?)?.toInt() ?? 3,
        nextMilestoneBonusXp:
            (json['nextMilestoneBonusXp'] as num?)?.toInt() ?? 10,
        totalFeedCount: (json['totalFeedCount'] as num?)?.toInt() ?? 0,
        lastDualFedDate: (json['lastDualFedDate'] as String?) ?? '',
        fedToday: (json['fedToday'] as bool?) ?? false,
        minRequiredScore: (json['minRequiredScore'] as num?)?.toInt() ?? 220,
        myScore: (json['myScore'] as num?)?.toInt(),
        friendScore: (json['friendScore'] as num?)?.toInt(),
        myQualified220: (json['myQualified220'] as bool?) ?? false,
        friendQualified220: (json['friendQualified220'] as bool?) ?? false,
        bothQualified220: (json['bothQualified220'] as bool?) ?? false,
        honestStatus: (json['honestStatus'] as String?) ?? 'BOTH_NEED_220',
        dailyPotentialXp: (json['dailyPotentialXp'] as num?)?.toInt() ?? 0,
      );
}

class PetNurtureResult {
  final bool ok;
  final bool fed;
  final String reason;
  final int xpGained;
  final int streakBonusXp;
  final SharedEnergyPet? pet;
  final GroupEnergyPet? petGroup;
  final String messageVi;
  final String messageEn;

  const PetNurtureResult({
    required this.ok,
    required this.fed,
    required this.reason,
    required this.xpGained,
    this.streakBonusXp = 0,
    this.pet,
    this.petGroup,
    this.messageVi = '',
    this.messageEn = '',
  });

  factory PetNurtureResult.fromJson(Map<String, dynamic> json) =>
      PetNurtureResult(
        ok: (json['ok'] as bool?) ?? true,
        fed: (json['fed'] as bool?) ?? false,
        reason: (json['reason'] as String?) ?? '',
        xpGained: (json['xpGained'] as num?)?.toInt() ?? 0,
        streakBonusXp: (json['streakBonusXp'] as num?)?.toInt() ?? 0,
        pet: json['pet'] is Map<String, dynamic>
            ? SharedEnergyPet.fromJson(json['pet'] as Map<String, dynamic>)
            : null,
        petGroup: json['petGroup'] is Map<String, dynamic>
            ? GroupEnergyPet.fromJson(json['petGroup'] as Map<String, dynamic>)
            : null,
        messageVi: (json['messageVi'] as String?) ?? '',
        messageEn: (json['messageEn'] as String?) ?? '',
      );
}

class PetGroupMember {
  final String id;
  final String name;
  final String avatar;
  final String friendCode;
  final int? score;
  final bool qualified220;
  final bool scoreHidden;
  final bool isSelf;

  const PetGroupMember({
    required this.id,
    required this.name,
    this.avatar = '',
    this.friendCode = '',
    this.score,
    this.qualified220 = false,
    this.scoreHidden = false,
    this.isSelf = false,
  });

  factory PetGroupMember.fromJson(Map<String, dynamic> json) => PetGroupMember(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        avatar: (json['avatar'] as String?) ?? '',
        friendCode: (json['friendCode'] as String?) ?? '',
        score: (json['score'] as num?)?.toInt(),
        qualified220: (json['qualified220'] as bool?) ?? false,
        scoreHidden: (json['scoreHidden'] as bool?) ?? false,
        isSelf: (json['isSelf'] as bool?) ?? false,
      );
}

class GroupEnergyPet {
  final String id;
  final String name;
  final String creatorId;
  final int xp;
  final int level;
  final String stage;
  final String stageVi;
  final String stageEn;
  final int nextLevelXp;
  final double progress;
  final int dualFedDays;
  final int streakDays;
  final int bestStreak;
  final int nextStreakDays;
  final int streakBonusXp;
  final int baseDailyXp;
  final int nextMilestoneDays;
  final int nextMilestoneBonusXp;
  final int totalFeedCount;
  final String lastDualFedDate;
  final bool fedToday;
  final int minRequiredScore;
  final int minMembers;
  final int maxMembers;
  final bool allQualified220;
  final int dailyPotentialXp;
  final List<PetGroupMember> members;

  const GroupEnergyPet({
    required this.id,
    this.name = 'Mầm Nắng',
    this.creatorId = '',
    this.xp = 0,
    this.level = 1,
    this.stage = 'egg',
    this.stageVi = 'Trứng Ánh Sáng',
    this.stageEn = 'Luminous Egg',
    this.nextLevelXp = 100,
    this.progress = 0.0,
    this.dualFedDays = 0,
    this.streakDays = 0,
    this.bestStreak = 0,
    this.nextStreakDays = 1,
    this.streakBonusXp = 0,
    this.baseDailyXp = 0,
    this.nextMilestoneDays = 3,
    this.nextMilestoneBonusXp = 10,
    this.totalFeedCount = 0,
    this.lastDualFedDate = '',
    this.fedToday = false,
    this.minRequiredScore = 220,
    this.minMembers = 2,
    this.maxMembers = 10,
    this.allQualified220 = false,
    this.dailyPotentialXp = 0,
    this.members = const [],
  });

  factory GroupEnergyPet.fromJson(Map<String, dynamic> json) => GroupEnergyPet(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?)?.trim().isNotEmpty == true
            ? (json['name'] as String).trim()
            : 'Mầm Nắng',
        creatorId: (json['creatorId'] as String?) ?? '',
        xp: (json['xp'] as num?)?.toInt() ?? 0,
        level: (json['level'] as num?)?.toInt() ?? 1,
        stage: (json['stage'] as String?) ?? 'egg',
        stageVi: (json['stageVi'] as String?) ?? 'Trứng Ánh Sáng',
        stageEn: (json['stageEn'] as String?) ?? 'Luminous Egg',
        nextLevelXp: (json['nextLevelXp'] as num?)?.toInt() ?? 100,
        progress: (json['progress'] as num?)?.toDouble() ?? 0.0,
        dualFedDays: (json['dualFedDays'] as num?)?.toInt() ?? 0,
        streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
        bestStreak: (json['bestStreak'] as num?)?.toInt() ?? 0,
        nextStreakDays: (json['nextStreakDays'] as num?)?.toInt() ?? 1,
        streakBonusXp: (json['streakBonusXp'] as num?)?.toInt() ?? 0,
        baseDailyXp: (json['baseDailyXp'] as num?)?.toInt() ?? 0,
        nextMilestoneDays: (json['nextMilestoneDays'] as num?)?.toInt() ?? 3,
        nextMilestoneBonusXp:
            (json['nextMilestoneBonusXp'] as num?)?.toInt() ?? 10,
        totalFeedCount: (json['totalFeedCount'] as num?)?.toInt() ?? 0,
        lastDualFedDate: (json['lastDualFedDate'] as String?) ?? '',
        fedToday: (json['fedToday'] as bool?) ?? false,
        minRequiredScore: (json['minRequiredScore'] as num?)?.toInt() ?? 220,
        minMembers: (json['minMembers'] as num?)?.toInt() ?? 2,
        maxMembers: (json['maxMembers'] as num?)?.toInt() ?? 10,
        allQualified220: (json['allQualified220'] as bool?) ?? false,
        dailyPotentialXp: (json['dailyPotentialXp'] as num?)?.toInt() ?? 0,
        members: ((json['members'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(PetGroupMember.fromJson)
            .toList(),
      );
}

/// Cheer or comfort encouragement message sent between friends.
class FriendEncouragement {
  final String id;
  final String friendshipId;
  final String senderId;
  final String recipientId;
  final String senderName;
  final String senderAvatar;
  final String recipientName;
  final String friendCode;
  final String kind; // 'cheer' | 'comfort'
  final String message;
  final bool isAuto;
  final bool isMine;
  final int? recipientScore;
  final DateTime createdAt;

  const FriendEncouragement({
    required this.id,
    required this.friendshipId,
    required this.senderId,
    required this.recipientId,
    required this.senderName,
    this.senderAvatar = '',
    this.recipientName = '',
    this.friendCode = '',
    this.kind = 'cheer',
    required this.message,
    this.isAuto = false,
    this.isMine = false,
    this.recipientScore,
    required this.createdAt,
  });

  factory FriendEncouragement.fromJson(Map<String, dynamic> json) =>
      FriendEncouragement(
        id: (json['id'] as String?) ?? '',
        friendshipId: (json['friendshipId'] as String?) ?? '',
        senderId: (json['senderId'] as String?) ?? '',
        recipientId: (json['recipientId'] as String?) ?? '',
        senderName: (json['senderName'] as String?) ?? '',
        senderAvatar: (json['senderAvatar'] as String?) ?? '',
        recipientName: (json['recipientName'] as String?) ?? '',
        friendCode: (json['friendCode'] as String?) ?? '',
        kind: (json['kind'] as String?) ?? 'cheer',
        message: (json['message'] as String?) ?? '',
        isAuto: (json['isAuto'] as bool?) ?? false,
        isMine: (json['isMine'] as bool?) ?? false,
        recipientScore: (json['recipientScore'] as num?)?.toInt(),
        createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
            DateTime.now(),
      );
}

/// Public wellness & energy profile of a friend or friend-request candidate.
class FriendProfile {
  final String id;
  final String? friendshipId;
  final String name;
  final String fullName;
  final String username;
  final String firstName;
  final String avatar;
  final String friendCode;
  final int? latestScore;
  final int? todayAverageScore;
  final int? bestScore;
  final String? latestEmotion;
  final int totalCheckIns;
  final int streak;
  final bool scoreHidden;
  final bool hasAuraFrame;
  final bool hasSunbeams;
  final bool hasPinnacleAura;
  final String relationship; // 'accepted' | 'pending_sent' | 'pending_received' | 'none' | 'self'
  final SharedEnergyPet? pet;

  const FriendProfile({
    required this.id,
    this.friendshipId,
    required this.name,
    this.fullName = '',
    this.username = '',
    this.firstName = '',
    this.avatar = '',
    this.friendCode = '',
    this.latestScore,
    this.todayAverageScore,
    this.bestScore,
    this.latestEmotion,
    this.totalCheckIns = 0,
    this.streak = 0,
    this.scoreHidden = false,
    this.hasAuraFrame = false,
    this.hasSunbeams = false,
    this.hasPinnacleAura = false,
    this.relationship = 'none',
    this.pet,
  });

  /// Name used in cheer & comfort messages: ALWAYS uses the user's Username
  /// (never exposing Full name when Username is present).
  String get callName {
    final cleanUser = username.trim();
    if (cleanUser.isNotEmpty) return cleanUser;
    final cleanFirst = firstName.trim();
    if (cleanFirst.isNotEmpty) return cleanFirst;
    return name.trim();
  }

  String get displayFullName =>
      fullName.trim().isNotEmpty ? fullName.trim() : name.trim();

  /// Effective score displayed on leaderboards and used to unlock Aura Frames.
  int? get displayScore => scoreHidden ? null : (todayAverageScore ?? latestScore);

  bool get isLowEnergy =>
      !scoreHidden && displayScore != null && displayScore! > 0 && displayScore! < 200;

  factory FriendProfile.fromJson(Map<String, dynamic> json) => FriendProfile(
        id: (json['id'] as String?) ?? '',
        friendshipId: json['friendshipId'] as String?,
        name: (json['name'] as String?) ?? '',
        fullName: ((json['fullName'] as String?) ??
                (json['name'] as String?) ??
                '')
            .trim(),
        username: ((json['username'] as String?) ??
                (json['firstName'] as String?) ??
                '')
            .trim(),
        firstName: (json['firstName'] as String?)?.trim() ?? '',
        avatar: (json['avatar'] as String?) ?? '',
        friendCode: (json['friendCode'] as String?) ?? '',
        latestScore: (json['latestScore'] as num?)?.toInt(),
        todayAverageScore: (json['todayAverageScore'] as num?)?.toInt(),
        bestScore: (json['bestScore'] as num?)?.toInt(),
        latestEmotion: json['latestEmotion'] as String?,
        totalCheckIns: (json['totalCheckIns'] as num?)?.toInt() ?? 0,
        streak: (json['streak'] as num?)?.toInt() ?? 0,
        scoreHidden: (json['scoreHidden'] as bool?) ?? false,
        hasAuraFrame: (json['hasAuraFrame'] as bool?) ?? false,
        hasSunbeams: (json['hasSunbeams'] as bool?) ??
            ((((json['todayAverageScore'] as num?) ??
                        (json['latestScore'] as num?))
                    ?.toInt() ??
                0) >=
                500),
        hasPinnacleAura: (json['hasPinnacleAura'] as bool?) ??
            ((((json['todayAverageScore'] as num?) ??
                        (json['latestScore'] as num?))
                    ?.toInt() ??
                0) >=
                1000),
        relationship: (json['relationship'] as String?) ?? 'none',
        pet: json['pet'] is Map<String, dynamic>
            ? SharedEnergyPet.fromJson(json['pet'] as Map<String, dynamic>)
            : null,
      );
}

class FriendsOverview {
  final FriendProfile? myProfile;
  final List<FriendProfile> friends;
  final List<FriendProfile> incomingRequests;
  final List<FriendProfile> outgoingRequests;
  final List<FriendEncouragement> encouragements;
  final List<GroupEnergyPet> petGroups;

  const FriendsOverview({
    this.myProfile,
    this.friends = const [],
    this.incomingRequests = const [],
    this.outgoingRequests = const [],
    this.encouragements = const [],
    this.petGroups = const [],
  });

  factory FriendsOverview.fromJson(Map<String, dynamic> json) =>
      FriendsOverview(
        myProfile: json['myProfile'] is Map<String, dynamic>
            ? FriendProfile.fromJson(json['myProfile'] as Map<String, dynamic>)
            : null,
        friends: ((json['friends'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FriendProfile.fromJson)
            .toList(),
        incomingRequests: ((json['incomingRequests'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FriendProfile.fromJson)
            .toList(),
        outgoingRequests: ((json['outgoingRequests'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FriendProfile.fromJson)
            .toList(),
        encouragements: ((json['encouragements'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FriendEncouragement.fromJson)
            .toList(),
        petGroups: ((json['petGroups'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(GroupEnergyPet.fromJson)
            .toList(),
      );
}
