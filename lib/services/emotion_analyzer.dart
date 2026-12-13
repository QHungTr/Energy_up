import '../models/chat_conversation.dart';
import '../models/check_in.dart';

/// Emotion states extracted from live messages and conversation history to
/// drive the 3D Companion's facial expression, body language, and empathy.
enum CompanionEmotion {
  neutral,
  joy,
  dance,
  sad,
  cry,
  frustrated,
  worried,
  care,
  love,
  surprise,
  check,
  alert,
}

extension CompanionEmotionX on CompanionEmotion {
  /// String key understood by `web/chibi_3d.html` (`emote` / `emotion`).
  String get wireKey {
    switch (this) {
      case CompanionEmotion.joy:
        return 'happy';
      case CompanionEmotion.dance:
        return 'dance';
      case CompanionEmotion.sad:
        return 'sad';
      case CompanionEmotion.cry:
        return 'cry';
      case CompanionEmotion.frustrated:
        return 'frustrated';
      case CompanionEmotion.worried:
        return 'worried';
      case CompanionEmotion.care:
        return 'care';
      case CompanionEmotion.love:
        return 'love';
      case CompanionEmotion.surprise:
        return 'surprise';
      case CompanionEmotion.check:
        return 'check';
      case CompanionEmotion.alert:
        return 'alert';
      case CompanionEmotion.neutral:
        return 'neutral';
    }
  }

  /// Localized human-readable badge shown next to the 3D Companion.
  String label({required bool vi}) {
    switch (this) {
      case CompanionEmotion.dance:
      case CompanionEmotion.joy:
        return vi ? 'Vui vẻ · Cười nhảy' : 'Joyful · Happy bounce';
      case CompanionEmotion.cry:
        return vi ? 'Đồng cảm · Rưng rưng' : 'Tearful empathy';
      case CompanionEmotion.sad:
        return vi ? 'Buồn · Lắng nghe sâu' : 'Gentle sadness';
      case CompanionEmotion.frustrated:
        return vi
            ? 'Bực tức · Quá tải công việc'
            : 'Frustrated · Overworked';
      case CompanionEmotion.worried:
        return vi ? 'Lo lắng · Bất an' : 'Worried · Anxious';
      case CompanionEmotion.care:
        return vi ? 'Dịu dàng · An ủi' : 'Warm comfort';
      case CompanionEmotion.love:
        return vi ? 'Ấm áp · Yêu thương' : 'Affectionate';
      case CompanionEmotion.surprise:
        return vi ? 'Ngạc nhiên · Chú ý' : 'Surprised';
      case CompanionEmotion.check:
        return vi ? 'Quan tâm · Hỏi thăm' : 'Attentive check-in';
      case CompanionEmotion.alert:
        return vi ? 'Lo lắng · Nhắc đi khám' : 'Caring alert';
      case CompanionEmotion.neutral:
        return vi ? 'Thư thái · Sẵn sàng' : 'Calm · Ready';
    }
  }
}

class ConversationMemoryInsight {
  final CompanionEmotion dominantMood;
  final List<String> recurringTopics;
  final String promptSummary;

  const ConversationMemoryInsight({
    required this.dominantMood,
    required this.recurringTopics,
    required this.promptSummary,
  });
}

class ConversationEmotionAnalyzer {
  static final _alertPattern = RegExp(
    r'(cấp cứu|đau ngực|khó thở|ngất|co giật|liệt mặt|yếu nửa người|nói ngọng|tự tử|tự hại|muốn chết|emergency|chest pain|shortness of breath|stroke|seizure|suicid|self-harm)',
  );

  static final _cryPattern = RegExp(
    r'(khóc|nước mắt|òa khóc|bật khóc|buồn quá|tủi thân|đau lòng|tan nát|chia tay|mất mát|tang|thất tình|tuyệt vọng|cô đơn quá|bế tắc|chịu không nổi|khổ quá|cry|crying|tears|sobbing|heartbroken|devastated|grief|hopeless|miserable|feel like crying|:\(|T_T|😭|😢)',
  );

  static final _frustratedPattern = RegExp(
    r'(bực tức|bực mình|bực bội|tức giận|tức quá|cáu quá|cáu|ức chế|quá tải|làm việc quá nhiều|làm quá nhiều|làm suốt|tăng ca|ot suốt|chạy deadline|ngập đầu|phát điên|kiệt vì việc|frustrated|overworked|working too much|too much work|angry|annoyed|mad|fed up|pissed|irritated|😤|😡|🤬)',
  );

  static final _worriedPattern = RegExp(
    r'(lo lắng|lo quá|lo âu|bất an|hồi hộp|nơm nớp|không yên|bồn chồn|sợ quá|sợ hãi|áp lực quá|hoang mang|rối bời|worried|anxious|anxiety|nervous|uneasy|scared|afraid|panicking|😰|😟|😨)',
  );

  static final _sadPattern = RegExp(
    r'(buồn|chán|nản|trống rỗng|thất vọng|cô đơn|mất hứng|tụt mood|hụt hẫng|u buồn|sad|down|lonely|upset|unhappy|depressed|blue|discouraged|disappointed)',
  );

  static final _joyDancePattern = RegExp(
    r'(vui quá|hạnh phúc quá|tuyệt vời|quá đỉnh|đậu rồi|thành công rồi|trúng tuyển|thắng rồi|khỏe hẳn|hết đau rồi|cười|nhảy|múa|yêu đời|hào hứng|phấn khích|quá đã|may quá|thích quá|haha|hehe|hihi|yay|woohoo|awesome|amazing|celebrate|overjoyed|so happy|laugh|dance|thrilled|😄|😁|🥳|🎉)',
  );

  static final _joyPattern = RegExp(
    r'(vui|ổn hơn|đỡ hơn|thoải mái|nhẹ nhõm|tích cực|ngủ ngon|hài lòng|thư giãn|tươi tỉnh|happy|glad|good news|better|relieved|cheerful|smiling|great|nice)',
  );

  static final _lovePattern = RegExp(
    r'(cảm ơn|cám ơn|thương|yêu quá|quý|biết ơn|dễ thương|tuyệt|thank|thanks|grateful|appreciate|love you|sweet|kind|cute|💖|❤️|🥰)',
  );

  static final _surprisePattern = RegExp(
    r'(thật hả|thật sao|trời ơi|bất ngờ|ngạc nhiên|không ngờ|úi|ủa|sốc|omg|wow|really|surprised|shocked|unbelievable|no way|😮|😲)',
  );

  static final _carePattern = RegExp(
    r'(mệt|đuối|uể oải|kiệt sức|căng thẳng|stress|áp lực|mất ngủ|khó ngủ|nhức đầu|chóng mặt|oải|tired|exhausted|stressed|overwhelmed|insomnia|burnout)',
  );

  static final _checkPattern = RegExp(
    r'(đau|mỏi|tê|nhức|sốt|ho|bụng|dạ dày|khớp|gối|lưng|vai|cổ|ngứa|mẩn|pain|ache|fever|cough|numb|knee|joint|stomach|dizzy|symptom)',
  );

  /// Detects the appropriate 3D expression from user text, optional assistant reply,
  /// optional server emote hint, and recent chat turns.
  static CompanionEmotion analyzeTurn({
    required String userText,
    String assistantReply = '',
    String serverEmote = '',
    List<Map<String, String>> recentHistory = const [],
  }) {
    final u = userText.toLowerCase().trim();
    final combined = '$u ${assistantReply.toLowerCase()}';

    if (_alertPattern.hasMatch(combined) || serverEmote == 'alert') {
      return CompanionEmotion.alert;
    }

    // Check explicit expressive triggers on the user's current words first!
    if (_cryPattern.hasMatch(u) || serverEmote == 'cry') {
      return CompanionEmotion.cry;
    }
    if (_frustratedPattern.hasMatch(u) ||
        serverEmote == 'frustrated' ||
        serverEmote == 'angry') {
      return CompanionEmotion.frustrated;
    }
    if (_worriedPattern.hasMatch(u) ||
        serverEmote == 'worried' ||
        serverEmote == 'anxious') {
      return CompanionEmotion.worried;
    }
    if (_joyDancePattern.hasMatch(u) || serverEmote == 'dance') {
      return CompanionEmotion.dance;
    }
    if (_surprisePattern.hasMatch(u) || serverEmote == 'surprise') {
      return CompanionEmotion.surprise;
    }
    if (_sadPattern.hasMatch(u) || serverEmote == 'sad') {
      // Escalate to cry if recent history shows sustained sadness across turns
      var priorSadTurns = 0;
      for (final turn in recentHistory.reversed.take(4)) {
        if (turn['role'] == 'user') {
          final prev = (turn['content'] ?? '').toLowerCase();
          if (_sadPattern.hasMatch(prev) || _cryPattern.hasMatch(prev)) {
            priorSadTurns++;
          }
        }
      }
      return priorSadTurns >= 1 ? CompanionEmotion.cry : CompanionEmotion.sad;
    }
    if (_lovePattern.hasMatch(u) || serverEmote == 'love') {
      return CompanionEmotion.love;
    }
    if (_joyPattern.hasMatch(u) ||
        serverEmote == 'happy' ||
        serverEmote == 'joy') {
      return CompanionEmotion.joy;
    }
    if (_carePattern.hasMatch(u) || serverEmote == 'care') {
      return CompanionEmotion.care;
    }
    if (_checkPattern.hasMatch(u) || serverEmote == 'check') {
      return CompanionEmotion.check;
    }

    // Inspect assistant reply nuance if user phrasing was short/ambiguous
    final r = assistantReply.toLowerCase();
    if (RegExp(r'(chúc mừng|tuyệt vời quá|vui quá|hạnh phúc|congratulations|proud of you)')
        .hasMatch(r)) {
      return CompanionEmotion.dance;
    }
    if (RegExp(r'(thương bạn|đừng khóc|mình ôm|đau lòng|here for you|it is okay to cry)')
        .hasMatch(r)) {
      return CompanionEmotion.cry;
    }

    if (serverEmote == 'wave') return CompanionEmotion.love;
    return CompanionEmotion.neutral;
  }

  /// Mines emotion trends and recurring themes from saved conversations and
  /// today's energy check-ins so the 3D AI remembers how the user has been doing.
  static ConversationMemoryInsight mineMemory({
    required List<ChatConversation> conversations,
    required List<CheckIn> todayCheckIns,
    required bool vi,
  }) {
    final userLines = <String>[];
    for (final conv in conversations.take(6)) {
      for (final m in conv.messages) {
        if (m.isUser && m.content.trim().isNotEmpty) {
          userLines.add(m.content.trim());
        }
      }
    }

    var joyScore = 0;
    var sadScore = 0;
    var stressScore = 0;
    final topics = <String>[];

    void addTopic(String label) {
      if (!topics.contains(label)) topics.add(label);
    }

    for (final line in userLines) {
      final low = line.toLowerCase();
      if (_joyDancePattern.hasMatch(low) || _joyPattern.hasMatch(low)) {
        joyScore++;
      }
      if (_cryPattern.hasMatch(low) || _sadPattern.hasMatch(low)) {
        sadScore++;
      }
      if (_carePattern.hasMatch(low)) {
        stressScore++;
      }
      if (RegExp(r'(ngủ|mất ngủ|insomnia|sleep)').hasMatch(low)) {
        addTopic(vi ? 'giấc ngủ' : 'sleep');
      }
      if (RegExp(r'(mỏi gối|tê tay|đau lưng|vai gáy|nhức đầu|knee|numb|headache)')
          .hasMatch(low)) {
        addTopic(vi ? 'nhức mỏi cơ khớp' : 'body soreness/aches');
      }
      if (RegExp(r'(công việc|học|thi|áp lực|stress|work|exam|pressure)')
          .hasMatch(low)) {
        addTopic(vi ? 'công việc & áp lực' : 'work/study stress');
      }
      if (RegExp(r'(vui|hạnh phúc|thành công|tốt|happy|good news|grateful)')
          .hasMatch(low)) {
        addTopic(vi ? 'tin vui & niềm vui' : 'happy moments');
      }
      if (RegExp(r'(buồn|khóc|cô đơn|sad|cry|lonely)').hasMatch(low)) {
        addTopic(vi ? 'nỗi buồn cần sẻ chia' : 'sadness/heavy feelings');
      }
    }

    CompanionEmotion dominant = CompanionEmotion.neutral;
    if (sadScore > joyScore && sadScore >= 2) {
      dominant = CompanionEmotion.cry;
    } else if (sadScore > joyScore && sadScore == 1) {
      dominant = CompanionEmotion.sad;
    } else if (joyScore > sadScore && joyScore >= 1) {
      dominant = CompanionEmotion.joy;
    } else if (stressScore >= 1) {
      dominant = CompanionEmotion.care;
    }

    // Factor in today's Hawkins energy check-ins if any exist
    String energySnippet = '';
    if (todayCheckIns.isNotEmpty) {
      final avg = getDailyEnergy(todayCheckIns);
      final latest = todayCheckIns.last;
      if (avg < 150 && dominant == CompanionEmotion.neutral) {
        dominant = CompanionEmotion.care;
      } else if (avg >= 500 && dominant == CompanionEmotion.neutral) {
        dominant = CompanionEmotion.joy;
      }
      energySnippet = vi
          ? 'Điểm năng lượng hôm nay: $avg (${latest.emotion}).'
          : "Today's energy score: $avg (${latest.emotion}).";
    }

    final snippets = userLines.take(3).map((s) {
      final clean = s.replaceAll(RegExp(r'\s+'), ' ');
      return clean.length > 75 ? '${clean.substring(0, 75)}...' : clean;
    }).toList();

    final parts = <String>[];
    if (topics.isNotEmpty) {
      parts.add(vi
          ? 'Chủ đề gần đây từ các cuộc trò chuyện: ${topics.join(', ')}.'
          : 'Recent conversation themes: ${topics.join(', ')}.');
    }
    if (snippets.isNotEmpty) {
      parts.add(vi
          ? 'Điều người dùng từng tâm sự: "${snippets.join('" | "')}".'
          : 'Previous things shared: "${snippets.join('" | "')}".');
    }
    if (energySnippet.isNotEmpty) {
      parts.add(energySnippet);
    }

    return ConversationMemoryInsight(
      dominantMood: dominant,
      recurringTopics: topics,
      promptSummary: parts.join(' '),
    );
  }

  /// Strips an optional `[EMOTE:xyz]` marker from an LLM response while
  /// returning both the clean spoken text and extracted emote tag.
  static ({String text, String emote}) extractEmoteTag(String raw) {
    final re = RegExp(r'\[EMOTE\s*:\s*([a-zA-Z_]+)\s*\]', caseSensitive: false);
    final match = re.firstMatch(raw);
    final tag = match?.group(1)?.toLowerCase().trim() ?? '';
    final cleaned = raw.replaceAll(re, '').replaceAll(RegExp(r'\s+'), ' ').trim();
    return (text: cleaned, emote: tag);
  }
}

/// Dynamic, persistently learned companion personality shaped after every chat
/// turn so the 3D AI gradually resonates with how the user talks and feels.
class CompanionPersona {
  final double warmth;
  final double playfulness;
  final double brevity;
  final double depth;
  final int turnsLearned;

  const CompanionPersona({
    this.warmth = 0.55,
    this.playfulness = 0.45,
    this.brevity = 0.65,
    this.depth = 0.50,
    this.turnsLearned = 0,
  });

  factory CompanionPersona.fromJson(Map<String, dynamic> json) =>
      CompanionPersona(
        warmth: ((json['warmth'] as num?)?.toDouble() ?? 0.55).clamp(0.0, 1.0),
        playfulness:
            ((json['playfulness'] as num?)?.toDouble() ?? 0.45).clamp(0.0, 1.0),
        brevity:
            ((json['brevity'] as num?)?.toDouble() ?? 0.65).clamp(0.0, 1.0),
        depth: ((json['depth'] as num?)?.toDouble() ?? 0.50).clamp(0.0, 1.0),
        turnsLearned: (json['turnsLearned'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'warmth': warmth,
        'playfulness': playfulness,
        'brevity': brevity,
        'depth': depth,
        'turnsLearned': turnsLearned,
      };

  /// Updates trait weights gradually after each real conversation turn.
  CompanionPersona evolve({
    required String userText,
    required CompanionEmotion emotion,
  }) {
    final clean = userText.trim();
    final low = clean.toLowerCase();
    var w = warmth;
    var p = playfulness;
    var b = brevity;
    var d = depth;

    const step = 0.07;

    if (emotion == CompanionEmotion.cry ||
        emotion == CompanionEmotion.sad ||
        emotion == CompanionEmotion.worried ||
        emotion == CompanionEmotion.frustrated ||
        emotion == CompanionEmotion.care ||
        emotion == CompanionEmotion.love) {
      w = (w + step * 1.4).clamp(0.15, 0.98);
      d = (d + step * 0.9).clamp(0.15, 0.98);
      p = (p - step * 0.4).clamp(0.15, 0.95);
    } else if (emotion == CompanionEmotion.dance ||
        emotion == CompanionEmotion.joy ||
        emotion == CompanionEmotion.surprise) {
      p = (p + step * 1.4).clamp(0.15, 0.98);
      w = (w + step * 0.7).clamp(0.15, 0.98);
    }

    if (RegExp(r'(haha|hehe|hihi|😂|🤣|😄|🥳|đỉnh|vui quá|yay)').hasMatch(low)) {
      p = (p + step).clamp(0.15, 0.98);
    }

    if (clean.length <= 55) {
      b = (b + step * 0.9).clamp(0.20, 0.98);
    } else if (clean.length >= 120) {
      b = (b - step * 0.5).clamp(0.20, 0.95);
      d = (d + step * 1.1).clamp(0.20, 0.98);
    }

    return CompanionPersona(
      warmth: double.parse(w.toStringAsFixed(3)),
      playfulness: double.parse(p.toStringAsFixed(3)),
      brevity: double.parse(b.toStringAsFixed(3)),
      depth: double.parse(d.toStringAsFixed(3)),
      turnsLearned: turnsLearned + 1,
    );
  }

  /// Short human-readable personality tag shown on the 3D Companion card.
  String badgeLabel({required bool vi}) {
    if (turnsLearned == 0) {
      return vi ? 'Tính cách: Đang đồng điệu cùng bạn' : 'Persona: Attuning to you';
    }
    final String style;
    if (playfulness >= 0.60 && warmth >= 0.58) {
      style = vi ? 'Hóm hỉnh & Ấm áp' : 'Playful & Warm';
    } else if (warmth >= 0.65 && depth >= 0.58) {
      style = vi ? 'Dịu dàng & Thấu cảm' : 'Tender & Deep';
    } else if (playfulness >= 0.60) {
      style = vi ? 'Vui tính & Tích cực' : 'Upbeat & Playful';
    } else if (depth >= 0.62) {
      style = vi ? 'Điềm tĩnh & Sâu sắc' : 'Thoughtful & Grounded';
    } else if (brevity >= 0.68) {
      style = vi ? 'Nhanh nhạy & Gần gũi' : 'Crisp & Attentive';
    } else {
      style = vi ? 'Chân thành & Tinh tế' : 'Warm & Perceptive';
    }
    return vi ? 'Tính cách: $style' : 'Persona: $style';
  }

  /// Compact prompt instruction passed to LLM endpoints so tone matches the user.
  String toPromptProfile({required bool vi}) {
    final traits = <String>[];
    if (warmth >= 0.62) {
      traits.add(vi ? 'rất ấm áp, dịu dàng và giàu sự vỗ về' : 'deeply warm and comforting');
    }
    if (playfulness >= 0.58) {
      traits.add(vi ? 'tự nhiên pha chút vui tươi, hóm hỉnh như bạn thân' : 'lightly playful and upbeat like a close friend');
    }
    if (depth >= 0.58) {
      traits.add(vi ? 'tinh tế, thấu cảm chiều sâu tâm lý' : 'emotionally perceptive and thoughtful');
    }
    if (brevity >= 0.65) {
      traits.add(vi ? 'trò chuyện súc tích 1-3 câu tự nhiên, không dông dài' : 'crisp 1-3 sentence conversational flow without rambling');
    }
    if (traits.isEmpty) {
      traits.add(vi ? 'chân thành, tự nhiên và lắng nghe khéo léo' : 'genuine, warm, and naturally attentive');
    }
    return vi
        ? 'Sau $turnsLearned lượt tâm sự, phong cách hợp nhất với bạn là: ${traits.join(', ')}.'
        : 'After $turnsLearned turns together, your matched persona is: ${traits.join(', ')}.';
  }
}
