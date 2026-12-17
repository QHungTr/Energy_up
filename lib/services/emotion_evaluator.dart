import '../models/hawkins.dart';
import 'affective_lexicon_data.dart';

/// Structured evaluation of a user's free-text emotional or bodily state against
/// Dr. David Hawkins' Map of Consciousness / Energy scale (20–1000).
class CustomEmotionAssessment {
  final String customLabel;
  final int score;
  final HawkinsLevel level;
  final bool isHigh; // true when score >= 200
  final String emoji;
  final String reasonVi;
  final String reasonEn;
  final List<String> matchedCues;
  final bool hasDirectMatch;

  const CustomEmotionAssessment({
    required this.customLabel,
    required this.score,
    required this.level,
    required this.isHigh,
    required this.emoji,
    required this.reasonVi,
    required this.reasonEn,
    this.matchedCues = const [],
    this.hasDirectMatch = true,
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

class _CompiledCandidate {
  final String needle;
  final bool isAsciiFallback;
  final bool isEmoji;
  final AffectiveCueRule rule;

  const _CompiledCandidate({
    required this.needle,
    required this.isAsciiFallback,
    required this.isEmoji,
    required this.rule,
  });
}

class _SpanMatch {
  final int start;
  final int end;
  final _CompiledCandidate candidate;

  const _SpanMatch(this.start, this.end, this.candidate);

  bool overlaps(_SpanMatch other) => start < other.end && other.start < end;
}

/// Multi-layer Bilingual (Vietnamese + English + Emoji) Affective & Somatic NLP Evaluator.
///
/// Combines:
/// 1. Vietnamese tone-mark orthography normalization & expressive elongation collapsing
///    (e.g. "mệtttt quááá" -> "mệt quá", "khoẻ" -> "khỏe", colloquial abbreviations).
/// 2. Longest-phrase-first non-overlapping span matching across 1,000+ affective,
///    psychological, and bodily/somatic expressions (`kAffectiveLexiconRules`), preventing
///    compound collisions (e.g. "buồn cười" = Joy 540 vs "buồn ngủ" = Fatigue 75 vs "buồn" = Grief 75).
/// 3. Contextual negation, double-negation ("chưa đỡ mệt", "chưa hết buồn"), alleviation
///    ("đỡ mệt", "bớt lo"), prefix/suffix intensifiers ("mệt quá", "rất mệt"), diminishers
///    ("hơi mệt"), and contrastive discourse clauses ("tuy... nhưng...", "nhưng vẫn").
class CustomEmotionEvaluator {
  static final List<_CompiledCandidate> _sortedCandidates = _compileCandidates();

  static List<_CompiledCandidate> _compileCandidates() {
    final out = <_CompiledCandidate>[];
    final emojiCheck = RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
      unicode: true,
    );

    for (final rule in kAffectiveLexiconRules) {
      for (final raw in rule.terms) {
        final norm = _normalizeText(raw);
        if (norm.isEmpty) continue;
        out.add(_CompiledCandidate(
          needle: norm,
          isAsciiFallback: false,
          isEmoji: emojiCheck.hasMatch(norm),
          rule: rule,
        ));
      }
      for (final rawAscii in rule.safeAsciiTerms) {
        final normAscii = _stripDiacritics(_normalizeText(rawAscii));
        if (normAscii.isEmpty) continue;
        out.add(_CompiledCandidate(
          needle: normAscii,
          isAsciiFallback: true,
          isEmoji: false,
          rule: rule,
        ));
      }
    }

    // Sort longest phrases first; prefer exact accented terms over ASCII fallbacks on ties.
    out.sort((a, b) {
      final lenCmp = b.needle.length.compareTo(a.needle.length);
      if (lenCmp != 0) return lenCmp;
      if (a.isAsciiFallback != b.isAsciiFallback) {
        return a.isAsciiFallback ? 1 : -1;
      }
      return 0;
    });
    return out;
  }

  // Negation tokens that invert polarity
  static const List<String> _pureNegations = [
    'không phải ',
    'không hề ',
    'không còn ',
    'không có ',
    'không thấy ',
    'chẳng thấy ',
    'chẳng hề ',
    'chưa thấy ',
    'đâu có ',
    'không ',
    'ko ',
    'k ',
    'kh ',
    'chẳng ',
    'chả ',
    'chưa ',
    'hông ',
    'hong ',
    'hem ',
    'thiếu ',
    'mất ',
    'not ',
    'never ',
    "don't ",
    'dont ',
    "doesn't ",
    "isn't ",
    'isnt ',
    "aren't ",
    "can't ",
    'cannot ',
    'without ',
    'lack of ',
    'lacking ',
    'no ',
  ];

  // Alleviation tokens ("less tired", "no longer sad", "đỡ mệt", "hết buồn")
  static const List<String> _fullReliefMarkers = [
    'hết ',
    'qua cơn ',
    'khỏi ',
    'no longer ',
    'free from ',
  ];

  static const List<String> _partialReliefMarkers = [
    'đỡ ',
    'bớt ',
    'vơi ',
    'giảm ',
    'less ',
  ];

  // Double-negation blockers before relief markers ("chưa hết mệt", "không đỡ buồn")
  static const List<String> _reliefBlockers = [
    'chưa ',
    'chua ',
    'không ',
    'khong ',
    'ko ',
    'chẳng ',
    'chang ',
    'not ',
  ];

  static const List<String> _strongIntensifiers = [
    'rất',
    'cực kỳ',
    'cực kì',
    'cực',
    'siêu',
    'vô cùng',
    'quá trời',
    'quá sức',
    'quá đỗi',
    'quá',
    'lắm',
    'ghê',
    'kinh khủng',
    'dã man',
    'thật sự',
    'thực sự',
    'hết sức',
    'vãi',
    'muốn xỉu',
    'muốn chết',
    'very',
    'extremely',
    'super',
    'so',
    'deeply',
    'terribly',
    'awfully',
    'really',
    'totally',
    'completely',
  ];

  static const List<String> _diminishers = [
    'hơi hơi',
    'hơi',
    'một chút',
    'một tí',
    'chút xíu',
    'chút',
    'tí',
    'nhẹ',
    'sương sương',
    'slightly',
    'a little',
    'a bit',
    'somewhat',
    'kinda',
    'mildly',
  ];

  /// Normalizes Vietnamese tone placement, collapses expressive character elongation
  /// ("mệtttt" -> "mệt", "buồnnn" -> "buồn"), and expands common chat shorthands.
  static String _normalizeText(String input) {
    var s = input.toLowerCase().trim();
    if (s.isEmpty) return s;

    // Normalize Vietnamese old/new tone placement variants
    const toneFixes = <String, String>{
      'oà': 'òa',
      'oá': 'óa',
      'oả': 'ỏa',
      'oã': 'õa',
      'oạ': 'ọa',
      'oè': 'òe',
      'oé': 'óe',
      'oẻ': 'ỏe',
      'oẽ': 'õe',
      'oẹ': 'ọe',
      'uỳ': 'ùy',
      'uý': 'úy',
      'uỷ': 'ủy',
      'uỹ': 'ũy',
      'uỵ': 'ụy',
    };
    toneFixes.forEach((k, v) {
      if (s.contains(k)) s = s.replaceAll(k, v);
    });

    // Collapse 3+ repeated characters ("mệtttt" -> "mệt", "quááá" -> "quá", "sooo" -> "so")
    s = s.replaceAllMapped(RegExp(r'(.)\1{2,}', unicode: true), (m) => m.group(1)!);

    // Collapse 2 repeated Vietnamese accented vowels or word-final consonants in Vietnamese words
    // (e.g. "mệtt" -> "mệt", "buồnn" -> "buồn", "chánn" -> "chán", "vuii" -> "vui")
    s = s.replaceAllMapped(
      RegExp(
        r'([àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ])\1+',
      ),
      (m) => m.group(1)!,
    );
    s = s.replaceAllMapped(
      RegExp(r'([a-zà-ỹ])([tnmchp])\2(?=$|[\s,.;:!?])'),
      (m) => '${m.group(1)}${m.group(2)}',
    );

    // Expand common Vietnamese chat shorthands at token boundaries
    s = s.replaceAllMapped(
      RegExp(r'(^|\s)(bt|bth|bthg)(?=$|\s|[,.!?])'),
      (m) => '${m.group(1)}bình thường',
    );

    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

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
    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  static Iterable<({int start, int end})> _findAllPhraseSpans(
    String haystack,
    String needle, {
    required bool isEmoji,
  }) sync* {
    if (needle.isEmpty || haystack.isEmpty) return;
    if (isEmoji) {
      var idx = haystack.indexOf(needle);
      while (idx >= 0) {
        yield (start: idx, end: idx + needle.length);
        idx = haystack.indexOf(needle, idx + needle.length);
      }
      return;
    }

    final escaped = RegExp.escape(needle);
    final re = RegExp(
      '(^|[\\s,.;:!?()\\-/"\'~…])($escaped)(?=\$|[\\s,.;:!?()\\-/"\'~…])',
      unicode: true,
    );
    for (final m in re.allMatches(haystack)) {
      final start = m.start + (m.group(1)?.length ?? 0);
      final end = start + (m.group(2)?.length ?? needle.length);
      yield (start: start, end: end);
    }
  }

  static bool _containsWord(String segment, List<String> words) {
    final segAscii = _stripDiacritics(segment);
    for (final w in words) {
      final escaped = RegExp.escape(w);
      final re = RegExp('(^|[\\s,.;:!?])$escaped(?=\$|[\\s,.;:!?])');
      if (re.hasMatch(segment)) return true;
      final wAscii = _stripDiacritics(w);
      if (wAscii.length >= 3) {
        final reA = RegExp('(^|[\\s,.;:!?])${RegExp.escape(wAscii)}(?=\$|[\\s,.;:!?])');
        if (reA.hasMatch(segAscii)) return true;
      }
    }
    return false;
  }

  /// Evaluates a free-text state description and returns a calibrated
  /// Hawkins assessment (`High >= 200` vs `Low < 200`).
  static CustomEmotionAssessment evaluate(String rawInput) {
    final cleanedDisplay = rawInput.trim().replaceAll(RegExp(r'\s+'), ' ');
    final label = cleanedDisplay.length > 60
        ? '${cleanedDisplay.substring(0, 57)}...'
        : cleanedDisplay;

    final normalized = _normalizeText(cleanedDisplay);
    final asciiFull = _stripDiacritics(normalized);

    // Detect concessive prefix ("tuy...", "mặc dù...", "dù...", "although...")
    final startsConcessive = RegExp(
      r'^(tuy |mặc dù |dù |cho dù |although |though |even though )',
    ).hasMatch(normalized);

    // Split on contrast markers so the post-contrast clause carries dominant weight
    final contrastRe = RegExp(
      r'\b(nhưng mà|nhưng vẫn|nhưng|tuy nhiên|mà vẫn|dù vậy|có điều|chỉ là|but|yet|however|still)\b',
    );
    final parts = normalized.split(contrastRe);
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

      double clauseWeight = 1.0;
      if (hasContrast) {
        if (pIdx == parts.length - 1) {
          clauseWeight = 2.25;
        } else if (pIdx == 0 && startsConcessive) {
          clauseWeight = 0.65;
        } else {
          clauseWeight = 0.90;
        }
      }

      // Collect non-overlapping longest-phrase matches in this clause
      // Note: part and partAscii share identical character indexing because
      // _stripDiacritics maps each single Vietnamese code unit 1-to-1.
      final accepted = <_SpanMatch>[];
      final sameLengthIndex = part.length == partAscii.length;

      for (final cand in _sortedCandidates) {
        if (cand.isAsciiFallback && !sameLengthIndex) continue;
        final target = cand.isAsciiFallback ? partAscii : part;
        if (!target.contains(cand.needle)) continue;

        for (final sp in _findAllPhraseSpans(
          target,
          cand.needle,
          isEmoji: cand.isEmoji,
        )) {
          final proposed = _SpanMatch(sp.start, sp.end, cand);
          final collides = accepted.any((existing) => existing.overlaps(proposed));
          if (!collides) {
            accepted.add(proposed);
          }
        }
      }

      accepted.sort((a, b) => a.start.compareTo(b.start));

      for (final match in accepted) {
        final rule = match.candidate.rule;
        final hitStart = match.start;
        final hitEnd = match.end;

        // Inspect immediate prefix window (up to 22 chars before match)
        final prefixStart = (hitStart - 22).clamp(0, part.length);
        final prefix = part.substring(prefixStart, hitStart);
        final prefixAscii = _stripDiacritics(prefix);

        // Inspect immediate suffix window (up to 18 chars after match) for Vietnamese
        // post-modifiers like "mệt quá", "buồn lắm", "vui ghê"
        final suffixEnd = (hitEnd + 18).clamp(0, part.length);
        final suffix = part.substring(hitEnd, suffixEnd);

        int effectiveScore = rule.score;
        String effectiveEmoji = rule.emoji;
        String cueVi = rule.cueVi;
        String cueEn = rule.cueEn;

        // 1. Check relief/alleviation markers ("hết mệt", "đỡ mệt", "bớt buồn")
        // while guarding against double negation ("chưa hết mệt", "không đỡ mệt")!
        final blockedRelief = _reliefBlockers.any(
          (b) => prefix.contains(b) || prefixAscii.contains(b),
        );
        final hasFullRelief = !blockedRelief &&
            _fullReliefMarkers.any(
              (m) =>
                  prefix.endsWith(m) ||
                  prefix.contains(m) ||
                  prefixAscii.contains(_stripDiacritics(m)),
            );
        final hasPartialRelief = !blockedRelief &&
            !hasFullRelief &&
            _partialReliefMarkers.any(
              (m) =>
                  prefix.endsWith(m) ||
                  prefix.contains(m) ||
                  prefixAscii.contains(_stripDiacritics(m)),
            );

        // 2. Check pure negation ("không vui", "ko ổn", "chưa khỏe", "không mệt")
        final hasPureNegation = !hasFullRelief &&
            !hasPartialRelief &&
            _pureNegations.any(
              (n) =>
                  prefix.endsWith(n) ||
                  prefix.contains(n) ||
                  prefixAscii.contains(_stripDiacritics(n)),
            );

        if (hasFullRelief && rule.score < 200) {
          effectiveScore = 250;
          effectiveEmoji = '😌';
          cueVi = 'đã hết ${rule.cueVi}';
          cueEn = 'relieved from ${rule.cueEn}';
        } else if (hasPartialRelief && rule.score < 200) {
          effectiveScore = 220;
          effectiveEmoji = '🌤';
          cueVi = 'đỡ ${rule.cueVi}';
          cueEn = 'easing ${rule.cueEn}';
        } else if (hasPureNegation || (blockedRelief && rule.score < 200)) {
          if (blockedRelief && rule.score < 200) {
            // "chưa hết mệt" / "không đỡ buồn" -> remains firmly Low!
            effectiveScore = rule.score;
          } else if (rule.score >= 200) {
            // Negated ANY constructive state ("không vui", "ko ổn", "không khỏe", "mất động lực") -> Low!
            effectiveScore = rule.score >= 500 ? 75 : 100;
            effectiveEmoji = '😔';
            cueVi = 'thiếu / không ${rule.cueVi}';
            cueEn = 'lacking ${rule.cueEn}';
          } else {
            // Negated Low state ("không mệt", "không buồn", "chẳng lo") -> Steady Neutral High
            effectiveScore = 250;
            effectiveEmoji = '😌';
            cueVi = 'không ${rule.cueVi}';
            cueEn = 'free of ${rule.cueEn}';
          }
        }

        // 3. Apply prefix/suffix intensifiers or diminishers
        double mult = clauseWeight * rule.baseWeight;
        final nearContext = '$prefix $suffix';
        if (_containsWord(nearContext, _strongIntensifiers)) {
          mult *= 1.35;
          if (effectiveScore < 200) {
            effectiveScore = (effectiveScore - 20).clamp(20, 175);
          } else if (effectiveScore >= 250) {
            effectiveScore = (effectiveScore + 35).clamp(250, 1000);
          }
        } else if (_containsWord(nearContext, _diminishers)) {
          mult *= 0.88;
          if (effectiveScore < 200) {
            // Keep strictly < 200 so "hơi mệt", "hơi buồn", "hơi bực" NEVER flips to High!
            effectiveScore =
                ((effectiveScore * 0.78) + (175 * 0.22)).round().clamp(20, 175);
          } else {
            effectiveScore =
                ((effectiveScore * 0.80) + (200 * 0.20)).round().clamp(200, 1000);
          }
        }

        weightedSum += effectiveScore * mult;
        totalWeight += mult;

        if (!cuesVi.contains(cueVi)) cuesVi.add(cueVi);
        if (!cuesEn.contains(cueEn)) cuesEn.add(cueEn);

        if (mult >= strongestWeight) {
          strongestWeight = mult;
          bestEmoji = effectiveEmoji;
        }
      }
    }

    int finalScore;
    String reasonVi;
    String reasonEn;
    final hasMatch = totalWeight > 0;

    if (hasMatch) {
      final rawAvg = (weightedSum / totalWeight).round().clamp(20, 1000);
      finalScore = snapToScale(rawAvg);
      // Guard polarity boundary: if weighted rawAvg is strictly < 195, never snap upward to 200!
      if (rawAvg < 195 && finalScore >= 200) {
        finalScore = 175;
      } else if (rawAvg >= 200 && finalScore < 200) {
        finalScore = 200;
      }

      final isHigh = finalScore >= 200;
      final lvl = getLevelForScore(finalScore);
      final cueStrVi = cuesVi.take(3).join(', ');
      final cueStrEn = cuesEn.take(3).join(', ');
      reasonVi = isHigh
          ? 'Đánh giá MỨC CAO ($finalScore · ${lvl.name}): Nhận diện tín hiệu tích cực ($cueStrVi), nằm từ ngưỡng Can đảm (200+) trở lên.'
          : 'Đánh giá MỨC THẤP ($finalScore · ${lvl.name}): Nhận diện tín hiệu căng/trầm hoặc hao hụt năng lượng ($cueStrVi), dưới ngưỡng 200 — hãy nghỉ ngơi & chăm sóc bản thân nhẹ nhàng nhé.';
      reasonEn = isHigh
          ? 'Rated HIGH ($finalScore · ${lvl.name}): Detected constructive signals ($cueStrEn) at or above the Courage threshold (200+).'
          : 'Rated LOW ($finalScore · ${lvl.name}): Detected heavy/draining signals ($cueStrEn) below 200 — take a gentle moment for rest and self-care.';
    } else {
      // Emoticon / punctuation micro-signals when text has no lexical emotion word
      final sadEmoticon = RegExp(r"(:\(|:'\(|t_t|-_-|;\(|=/|:\\)").hasMatch(asciiFull);
      final happyEmoticon = RegExp(r'(:\)|:d|\^\^|<3|:3)').hasMatch(asciiFull);
      if (sadEmoticon) {
        finalScore = 100;
        bestEmoji = '😔';
        reasonVi =
            'Đánh giá MỨC THẤP ($finalScore): Nhận diện ký hiệu tâm trạng trầm. Bạn có thể chọn mức điểm sát nhất ở thanh bên dưới.';
        reasonEn =
            'Rated LOW ($finalScore): Detected low-mood emoticon signal. Feel free to fine-tune on the scale below.';
      } else {
        finalScore = happyEmoticon ? 310 : 250;
        bestEmoji = happyEmoticon ? '🌿' : '😐';
        reasonVi = happyEmoticon
            ? 'Đánh giá MỨC CAO ($finalScore): Nhận diện sắc thái tươi tắn. Bạn có thể tinh chỉnh điểm ở bên dưới.'
            : 'Tạm xếp Trung tính ($finalScore): Chưa phát hiện từ khóa cảm xúc rõ rệt trong câu — hãy mô tả rõ hơn cảm giác (VD: mệt, lo, vui...) hoặc chạm chọn mức điểm bên dưới.';
        reasonEn = happyEmoticon
            ? 'Rated HIGH ($finalScore): Detected upbeat tone. You can fine-tune on the scale below.'
            : 'Estimated Neutral ($finalScore): No distinct emotion keyword detected yet — add more feeling words or tap a score below.';
      }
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
      hasDirectMatch: hasMatch,
    );
  }
}
