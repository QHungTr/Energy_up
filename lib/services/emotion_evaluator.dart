import '../models/hawkins.dart';

/// Structured evaluation of a user's free-text emotional state against
/// the Hawkins Consciousness / Energy scale (20–1000).
class CustomEmotionAssessment {
  final String customLabel;
  final int score;
  final HawkinsLevel level;
  final bool isHigh; // true when score >= 200
  final String emoji;
  final String reasonVi;
  final String reasonEn;
  final List<String> matchedCues;

  const CustomEmotionAssessment({
    required this.customLabel,
    required this.score,
    required this.level,
    required this.isHigh,
    required this.emoji,
    required this.reasonVi,
    required this.reasonEn,
    this.matchedCues = const [],
  });

  /// Converts into an [Emotion] instance preserving the user's exact text
  /// while assigning the evaluated Hawkins score & high/low band.
  Emotion toEmotion({String idPrefix = 'custom'}) => Emotion(
        '${idPrefix}_${customLabel.hashCode.abs()}',
        customLabel,
        emoji,
        score,
        isHigh ? 'high' : 'low',
      );
}

class _CueRule {
  final List<String> terms;
  final int score;
  final String emoji;
  final String cueVi;
  final String cueEn;
  const _CueRule(this.terms, this.score, this.emoji, this.cueVi, this.cueEn);
}

/// Evaluates arbitrary Vietnamese or English emotional descriptions entered by
/// the user and classifies them as High (>= 200) or Low (< 200) on the Hawkins scale.
class CustomEmotionEvaluator {
  static const List<_CueRule> _rules = [
    // Low energy (< 200)
    _CueRule(
      ['nhục', 'xấu hổ', 'hổ thẹn', 'tự ti', 'vô dụng', 'thảm hại', 'ghét bản thân', 'shame', 'ashamed', 'worthless', 'humiliated'],
      20,
      '😔',
      'tự ti / hổ thẹn',
      'shame / self-doubt',
    ),
    _CueRule(
      ['tội lỗi', 'hối hận', 'ân hận', 'day dứt', 'lỗi của mình', 'cắn rứt', 'guilt', 'guilty', 'regret', 'remorse'],
      30,
      '😞',
      'day dứt / tội lỗi',
      'guilt / regret',
    ),
    _CueRule(
      ['kiệt sức', 'cạn năng lượng', 'chán nản', 'vô cảm', 'thờ ơ', 'bất lực', 'tuyệt vọng', 'trống rỗng', 'buông xuôi', 'mệt rã rời', 'uể oải', 'burnout', 'exhausted', 'numb', 'apathy', 'hopeless', 'empty', 'drained'],
      50,
      '😶',
      'kiệt sức / trống rỗng',
      'exhaustion / apathy',
    ),
    _CueRule(
      ['buồn', 'đau buồn', 'khóc', 'tổn thương', 'cô đơn', 'lẻ loi', 'mất mát', 'nhớ nhà', 'chạnh lòng', 'tủi thân', 'thất vọng', 'sad', 'grief', 'lonely', 'heartbroken', 'crying', 'hurt', 'disappointed', 'down'],
      75,
      '😢',
      'buồn bã / chạnh lòng',
      'sadness / grief',
    ),
    _CueRule(
      ['lo lắng', 'lo âu', 'sợ', 'sợ hãi', 'hoang mang', 'bất an', 'hồi hộp', 'run', 'áp lực', 'căng thẳng', 'stress', 'overthinking', 'ngộp', 'panic', 'fear', 'anxious', 'anxiety', 'worried', 'stressed', 'nervous', 'overwhelmed', 'scared'],
      100,
      '😰',
      'lo âu / áp lực',
      'anxiety / stress',
    ),
    _CueRule(
      ['thèm', 'ham muốn', 'ghen tị', 'đố kỵ', 'sốt ruột', 'nôn nóng', 'tham vọng quá', 'bồn chồn', 'craving', 'desire', 'jealous', 'envious', 'restless', 'impatient'],
      125,
      '🌊',
      'bồn chồn / ham muốn',
      'restlessness / craving',
    ),
    _CueRule(
      ['tức giận', 'giận', 'bực', 'bực tức', 'bực bội', 'cáu', 'cáu gắt', 'khó chịu', 'ức chế', 'phẫn nộ', 'quá tải', 'mệt mỏi', 'điên tiết', 'angry', 'anger', 'furious', 'frustrated', 'irritated', 'annoyed', 'mad', 'tired', 'fatigued'],
      150,
      '😤',
      'bực bội / căng mệt',
      'anger / frustration',
    ),
    _CueRule(
      ['tự cao', 'kiêu ngạo', 'tự ái', 'hiếu thắng', 'cố chấp', 'bảo thủ', 'pride', 'ego', 'defensive', 'arrogant'],
      175,
      '⚡',
      'căng cứng / tự ái',
      'defensiveness / pride',
    ),

    // High energy (>= 200)
    _CueRule(
      ['can đảm', 'cố gắng', 'vượt qua', 'mạnh mẽ', 'kiên cường', 'quyết tâm', 'dũng cảm', 'tự tin hơn', 'bắt đầu lại', 'courage', 'brave', 'determined', 'resilient', 'trying', 'strong'],
      200,
      '🌱',
      'can đảm / cố gắng',
      'courage / determination',
    ),
    _CueRule(
      ['hy vọng', 'lạc quan', 'mong chờ', 'khởi sắc', 'tích cực hơn', 'hope', 'hopeful', 'optimistic', 'encouraged'],
      220,
      '🌤',
      'hy vọng / lạc quan',
      'hope / optimism',
    ),
    _CueRule(
      ['bình thường', 'ổn', 'tạm ổn', 'bình thản', 'nhẹ nhàng', 'thư giãn', 'thoải mái', 'không sao', 'chill', 'okay', 'ok', 'fine', 'neutral', 'calm', 'relaxed', 'steady'],
      250,
      '😌',
      'bình thản / ổn định',
      'calm / steady',
    ),
    _CueRule(
      ['sẵn lòng', 'hào hứng', 'nhiệt huyết', 'có động lực', 'muốn làm', 'hăng hái', 'sẵn sàng', 'năng suất', 'willing', 'motivated', 'eager', 'ready', 'productive', 'energized'],
      310,
      '🌿',
      'động lực / sẵn sàng',
      'motivated / willing',
    ),
    _CueRule(
      ['chấp nhận', 'nhẹ lòng', 'thanh thản', 'hài lòng', 'cân bằng', 'buông bỏ', 'an tâm', 'yên tâm', 'dễ chịu', 'accepting', 'acceptance', 'content', 'balanced', 'at ease', 'relieved'],
      350,
      '🌸',
      'nhẹ lòng / hài lòng',
      'acceptance / content',
    ),
    _CueRule(
      ['biết ơn', 'trân trọng', 'cảm kích', 'cảm ơn', 'may mắn', 'grateful', 'gratitude', 'thankful', 'blessed', 'appreciative'],
      375,
      '🙏',
      'biết ơn / trân trọng',
      'gratitude / appreciation',
    ),
    _CueRule(
      ['tỉnh táo', 'sáng suốt', 'tập trung', 'minh mẫn', 'rõ ràng', 'hiểu ra', 'thông suốt', 'lý trí', 'clarity', 'clear', 'focused', 'sharp', 'insightful', 'rational'],
      400,
      '✨',
      'sáng suốt / tập trung',
      'clarity / focus',
    ),
    _CueRule(
      ['yêu thương', 'ấm áp', 'hạnh phúc ấm áp', 'tràn đầy tình yêu', 'thương yêu', 'đồng cảm', 'từ bi', 'gắn kết', 'love', 'loving', 'warm', 'affectionate', 'compassionate', 'caring'],
      500,
      '💗',
      'ấm áp / yêu thương',
      'love / warmth',
    ),
    _CueRule(
      ['vui', 'vui vẻ', 'hạnh phúc', 'phấn khởi', 'rạng rỡ', 'tuyệt vời', 'yêu đời', 'sướng', 'cười', 'hân hoan', 'đỉnh', 'hứng khởi', 'joy', 'joyful', 'happy', 'delighted', 'excited', 'wonderful', 'amazing', 'thrilled', 'cheerful'],
      540,
      '☀️',
      'vui vẻ / hạnh phúc',
      'joy / happiness',
    ),
    _CueRule(
      ['bình yên', 'an yên', 'an lạc', 'tĩnh lặng', 'thư thái sâu', 'yên bình', 'bình an', 'peace', 'peaceful', 'serene', 'tranquil', 'stillness'],
      600,
      '🕊',
      'bình yên / an lạc',
      'peace / serenity',
    ),
    _CueRule(
      ['giác ngộ', 'thăng hoa', 'khai sáng', 'tràn ngập ánh sáng', 'cảm hứng sâu sắc', 'enlightened', 'enlightenment', 'transcendent', 'radiant'],
      700,
      '🌟',
      'thăng hoa / giác ngộ',
      'enlightenment / radiant',
    ),
    _CueRule(
      ['thuần thức', 'viên mãn tuyệt đối', 'đỉnh cao năng lượng', 'tuyệt đối trọn vẹn', 'pure consciousness', 'peak bliss', 'supreme'],
      1000,
      '👑',
      'đỉnh cao thuần thức',
      'pure consciousness',
    ),
  ];

  static const _negations = [
    'không ',
    'ko ',
    'k ',
    'chẳng ',
    'chả ',
    'chưa ',
    'hết ',
    'bớt ',
    'not ',
    "don't ",
    "isn't ",
    'no longer ',
    'less ',
  ];

  static String _stripDiacritics(String input) {
    const map = {
      'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
      'đ': 'd',
      'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
      'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
      'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
      'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
    };
    final sb = StringBuffer();
    for (final ch in input.toLowerCase().split('')) {
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  static int _indexOfWholePhrase(String haystack, String needle) {
    final escaped = RegExp.escape(needle);
    final re = RegExp(
      '(^|[\\s,.;:!?()\\-/"\'])$escaped(?=\$|[\\s,.;:!?()\\-/"\'])',
    );
    final m = re.firstMatch(haystack);
    if (m == null) return -1;
    return m.start + (m.group(1)?.length ?? 0);
  }

  /// Evaluates a free-text state description and returns a calibrated
  /// Hawkins assessment (`High >= 200` vs `Low < 200`).
  static CustomEmotionAssessment evaluate(String rawInput) {
    final cleaned = rawInput.trim().replaceAll(RegExp(r'\s+'), ' ');
    final label = cleaned.length > 60 ? '${cleaned.substring(0, 57)}...' : cleaned;
    final lower = cleaned.toLowerCase();
    final ascii = _stripDiacritics(lower);

    // Split on contrast words ("nhưng", "tuy nhiên", "nhưng mà", "but", "yet")
    // so the second clause carries slightly more weight (e.g. "hơi mệt nhưng vẫn vui").
    final contrastRe = RegExp(r'\b(nhưng mà|nhưng|tuy nhiên|mà vẫn|but|yet|however)\b');
    final parts = lower.split(contrastRe);
    final hasContrast = parts.length > 1;

    double weightedSum = 0;
    double totalWeight = 0;
    String bestEmoji = '😌';
    double strongestWeight = -1;
    final cuesVi = <String>[];
    final cuesEn = <String>[];

    for (var pIdx = 0; pIdx < parts.length; pIdx++) {
      final part = parts[pIdx].trim();
      if (part.isEmpty) continue;
      final partAscii = _stripDiacritics(part);
      final clauseWeight = hasContrast && pIdx == parts.length - 1 ? 1.65 : 1.0;

      for (final rule in _rules) {
        String? hit;
        int hitPos = -1;
        for (final term in rule.terms) {
          final tLower = term.toLowerCase();
          final idx1 = _indexOfWholePhrase(part, tLower);
          if (idx1 >= 0) {
            hit = term;
            hitPos = idx1;
            break;
          }
          // Only use diacritic-stripped match for multi-word or >= 4-char terms
          // so short Vietnamese words like "ổn" never collide with "on"/"công".
          final tAscii = _stripDiacritics(tLower);
          if (tAscii.length >= 4 || tAscii.contains(' ')) {
            final idx2 = _indexOfWholePhrase(partAscii, tAscii);
            if (idx2 >= 0) {
              hit = term;
              hitPos = idx2;
              break;
            }
          }
        }
        if (hit == null) continue;

        // Check immediate negation before the matched term
        final prefixStart = (hitPos - 14).clamp(0, part.length);
        final prefix = part.substring(prefixStart, hitPos.clamp(0, part.length));
        final prefixAscii = _stripDiacritics(prefix);
        final negated = _negations.any(
          (n) => prefix.contains(n) || prefixAscii.contains(_stripDiacritics(n)),
        );

        int effectiveScore = rule.score;
        String effectiveEmoji = rule.emoji;
        if (negated) {
          if (rule.score >= 250) {
            // Negated positive ("không vui", "not happy") -> drops below 200
            effectiveScore = 100;
            effectiveEmoji = '😔';
          } else if (rule.score < 200) {
            // Negated negative ("hết buồn", "bớt lo", "no longer stressed") -> lifts above 200
            effectiveScore = 250;
            effectiveEmoji = '😌';
          }
        }

        // Intensity modifiers
        double mult = clauseWeight;
        if (part.contains('rất ') ||
            part.contains('cực ') ||
            part.contains('quá ') ||
            part.contains('vô cùng') ||
            part.contains('very ') ||
            part.contains('extremely ') ||
            part.contains('so ')) {
          mult *= 1.3;
        } else if (part.contains('hơi ') ||
            part.contains('một chút') ||
            part.contains('chút ') ||
            part.contains('slightly ') ||
            part.contains('a bit ')) {
          // Mild intensity pulls slightly closer to 200
          effectiveScore = ((effectiveScore * 0.75) + (200 * 0.25)).round();
          mult *= 0.85;
        }

        weightedSum += effectiveScore * mult;
        totalWeight += mult;

        if (!cuesVi.contains(rule.cueVi)) cuesVi.add(rule.cueVi);
        if (!cuesEn.contains(rule.cueEn)) cuesEn.add(rule.cueEn);

        if (mult >= strongestWeight) {
          strongestWeight = mult;
          bestEmoji = effectiveEmoji;
        }
      }
    }

    int finalScore;
    String reasonVi;
    String reasonEn;

    if (totalWeight > 0) {
      final rawAvg = (weightedSum / totalWeight).round().clamp(20, 1000);
      finalScore = snapToScale(rawAvg);
      final isHigh = finalScore >= 200;
      final lvl = getLevelForScore(finalScore);
      final cueStrVi = cuesVi.take(3).join(', ');
      final cueStrEn = cuesEn.take(3).join(', ');
      reasonVi = isHigh
          ? 'Đánh giá MỨC CAO ($finalScore · ${lvl.name}): Nhận diện tín hiệu tích cực ($cueStrVi), nằm từ ngưỡng Can đảm (200+) trở lên.'
          : 'Đánh giá MỨC THẤP ($finalScore · ${lvl.name}): Nhận diện tín hiệu căng/trầm ($cueStrVi), dưới ngưỡng 200 — hãy chăm sóc bản thân nhẹ nhàng nhé.';
      reasonEn = isHigh
          ? 'Rated HIGH ($finalScore · ${lvl.name}): Detected constructive signals ($cueStrEn) at or above the Courage threshold (200+).'
          : 'Rated LOW ($finalScore · ${lvl.name}): Detected heavy/contracting signals ($cueStrEn) below 200 — a gentle moment for self-care.';
    } else {
      // Fallback neutral assessment when text has no clear emotional cue yet
      final looksPositive = ascii.contains('!') || ascii.contains(':)') || ascii.contains('^^');
      finalScore = looksPositive ? 310 : 250;
      bestEmoji = looksPositive ? '🌿' : '😌';
      reasonVi =
          'Đánh giá MỨC CAO ổn định ($finalScore): Trạng thái trung tính/cân bằng trên thang Hawkins. Bạn có thể kéo thanh điểm bên dưới nếu cảm thấy cao hơn hoặc thấp hơn.';
      reasonEn =
          'Rated STEADY HIGH ($finalScore): Balanced neutral state on the Hawkins scale. You can adjust the score slider below if it feels higher or lower.';
    }

    final level = getLevelForScore(finalScore);
    return CustomEmotionAssessment(
      customLabel: label.isEmpty ? 'Neutral' : label,
      score: finalScore,
      level: level,
      isHigh: finalScore >= 200,
      emoji: bestEmoji,
      reasonVi: reasonVi,
      reasonEn: reasonEn,
      matchedCues: cuesVi,
    );
  }
}
