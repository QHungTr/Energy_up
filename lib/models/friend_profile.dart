/// Public wellness & energy profile of a friend or friend-request candidate.
class FriendProfile {
  final String id;
  final String? friendshipId;
  final String name;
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
  final String relationship; // 'accepted' | 'pending_sent' | 'pending_received' | 'none' | 'self'

  const FriendProfile({
    required this.id,
    this.friendshipId,
    required this.name,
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
    this.relationship = 'none',
  });

  /// Effective score displayed on leaderboards and used to unlock Aura Frames.
  int? get displayScore => scoreHidden ? null : (todayAverageScore ?? latestScore);

  factory FriendProfile.fromJson(Map<String, dynamic> json) => FriendProfile(
        id: (json['id'] as String?) ?? '',
        friendshipId: json['friendshipId'] as String?,
        name: (json['name'] as String?) ?? '',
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
        relationship: (json['relationship'] as String?) ?? 'none',
      );
}

class FriendsOverview {
  final FriendProfile? myProfile;
  final List<FriendProfile> friends;
  final List<FriendProfile> incomingRequests;
  final List<FriendProfile> outgoingRequests;

  const FriendsOverview({
    this.myProfile,
    this.friends = const [],
    this.incomingRequests = const [],
    this.outgoingRequests = const [],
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
      );
}
