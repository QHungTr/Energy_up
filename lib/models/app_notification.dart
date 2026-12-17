/// Lightweight in-app & OS notification item for check-in greetings and
/// low-energy friend comfort alerts.
class AppNotificationItem {
  final String id;
  final String type; // 'checkin_greeting' | 'friend_low_energy'
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;
  final String? friendUserId;
  final String? friendUsername;
  final int? friendScore;

  const AppNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.friendUserId,
    this.friendUsername,
    this.friendScore,
  });

  bool get isFriendLowEnergy => type == 'friend_low_energy';
  bool get isCheckInGreeting => type == 'checkin_greeting';

  AppNotificationItem copyWith({bool? read}) => AppNotificationItem(
        id: id,
        type: type,
        title: title,
        body: body,
        createdAt: createdAt,
        read: read ?? this.read,
        friendUserId: friendUserId,
        friendUsername: friendUsername,
        friendScore: friendScore,
      );
}
