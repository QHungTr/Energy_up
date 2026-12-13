/// A single user or assistant turn inside a persisted AI conversation.
class ChatTurn {
  final String id;
  final String role; // 'user' | 'assistant'
  final String content;
  final String emote;
  final String modelMode;
  final DateTime timestamp;

  const ChatTurn({
    required this.id,
    required this.role,
    required this.content,
    this.emote = '',
    this.modelMode = '',
    required this.timestamp,
  });

  bool get isUser => role == 'user';

  factory ChatTurn.fromJson(Map<String, dynamic> json) {
    final parsedTs = json['timestamp'] is String
        ? DateTime.tryParse(json['timestamp'] as String)
        : null;
    return ChatTurn(
      id: (json['id'] as String?) ?? '',
      role: (json['role'] as String?) == 'user' ? 'user' : 'assistant',
      content: (json['content'] as String?) ?? '',
      emote: (json['emote'] as String?) ?? '',
      modelMode: (json['modelMode'] as String?) ?? '',
      timestamp: parsedTs ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role,
        'content': content,
        if (emote.isNotEmpty) 'emote': emote,
        if (modelMode.isNotEmpty) 'modelMode': modelMode,
        'timestamp': timestamp.toIso8601String(),
      };
}

/// Persisted AI conversation thread stored locally and synced to MongoDB Atlas.
class ChatConversation {
  final String id;
  final String mode; // 'chibi3d' | 'assistant'
  final String title;
  final String doctorName;
  final String lang; // 'vi' | 'en'
  final List<ChatTurn> messages;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ChatConversation({
    required this.id,
    required this.mode,
    required this.title,
    this.doctorName = '',
    required this.lang,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
  });

  static String deriveTitle(String firstQuestion) {
    final cleaned = firstQuestion.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return 'Cuộc trò chuyện AI';
    if (cleaned.length <= 64) return cleaned;
    return '${cleaned.substring(0, 61).trim()}...';
  }

  String get lastMessagePreview {
    if (messages.isEmpty) return '';
    final last = messages.last.content.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (last.length <= 92) return last;
    return '${last.substring(0, 89).trim()}...';
  }

  ChatConversation copyWith({
    String? title,
    String? doctorName,
    String? lang,
    List<ChatTurn>? messages,
    DateTime? updatedAt,
  }) =>
      ChatConversation(
        id: id,
        mode: mode,
        title: title ?? this.title,
        doctorName: doctorName ?? this.doctorName,
        lang: lang ?? this.lang,
        messages: messages ?? this.messages,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final rawMsgs = (json['messages'] as List?) ?? const [];
    final parsedCreated = json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null;
    final parsedUpdated = json['updatedAt'] is String
        ? DateTime.tryParse(json['updatedAt'] as String)
        : null;
    return ChatConversation(
      id: (json['id'] as String?) ?? '',
      mode: (json['mode'] as String?) == 'assistant' ? 'assistant' : 'chibi3d',
      title: (json['title'] as String?) ?? '',
      doctorName: (json['doctorName'] as String?) ?? '',
      lang: (json['lang'] as String?) == 'en' ? 'en' : 'vi',
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(ChatTurn.fromJson)
          .where((m) => m.content.trim().isNotEmpty)
          .toList(),
      createdAt: parsedCreated ?? DateTime.now(),
      updatedAt: parsedUpdated ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mode': mode,
        'title': title,
        'doctorName': doctorName,
        'lang': lang,
        'messages': messages.map((m) => m.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };
}
