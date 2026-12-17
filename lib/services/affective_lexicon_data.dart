/// Comprehensive Bilingual (Vietnamese + English + Emoji) Affective & Somatic Lexicon
/// combining Russell's Valence-Arousal-Dominance (VAD) dimensions, Plutchik's emotion
/// families, AFINN/NRC English affective vocabulary, Vietnamese VnEmoLex psychological
/// & bodily sensation expressions, colloquialisms, and unaccented Vietnamese tokens.
///
/// Mapped directly onto Dr. David R. Hawkins' Map of Consciousness (20–1000):
/// - Low / Contracting states (< 200): 20..175
/// - High / Constructive states (>= 200): 200..1000

class AffectiveCueRule {
  final List<String> terms;
  final List<String> safeAsciiTerms;
  final int score;
  final double baseWeight;
  final String emoji;
  final String cueVi;
  final String cueEn;

  const AffectiveCueRule({
    required this.terms,
    this.safeAsciiTerms = const [],
    required this.score,
    this.baseWeight = 1.0,
    required this.emoji,
    required this.cueVi,
    required this.cueEn,
  });
}

const List<AffectiveCueRule> kAffectiveLexiconRules = [
  // ===========================================================================
  // LOW ENERGY / CONTRACTING STATES (< 200)
  // ===========================================================================

  // 20 — Shame / Humiliation / Self-worthlessness
  AffectiveCueRule(
    terms: [
      'nhục', 'nhục nhã', 'xấu hổ', 'hổ thẹn', 'tự ti', 'mặc cảm',
      'vô dụng', 'thảm hại', 'ghét bản thân', 'tự ghét mình', 'kém cỏi',
      'thất bại thảm hại', 'bẽ mặt', 'mất mặt', 'ê chề', 'tủi nhục',
      'không đáng sống', 'chẳng ra gì', 'tồi tệ với chính mình',
      'shame', 'ashamed', 'humiliated', 'humiliation', 'worthless',
      'useless', 'pathetic', 'inferior', 'self-hatred', 'self-loathing',
      'disgraced', 'embarrassed', 'mortified', 'inadequate', 'unworthy',
    ],
    safeAsciiTerms: [
      'nhuc', 'nhuc nha', 'xau ho', 'ho then', 'tu ti', 'mac cam',
      'vo dung', 'tham hai', 'kem coi', 'be mat', 'tui nhuc',
    ],
    score: 20,
    baseWeight: 1.2,
    emoji: '😔',
    cueVi: 'tự ti / hổ thẹn',
    cueEn: 'shame / self-doubt',
  ),

  // 30 — Guilt / Regret / Remorse
  AffectiveCueRule(
    terms: [
      'tội lỗi', 'hối hận', 'ân hận', 'day dứt', 'cắn rứt', 'áy náy',
      'hối tiếc', 'lỗi của mình', 'lỗi tại mình', 'tự trách', 'trách bản thân',
      'có lỗi', 'mặc cảm tội lỗi',
      'guilt', 'guilty', 'regret', 'regretful', 'remorse', 'remorseful',
      'blaming myself', 'my fault', 'ashamed of what i did', 'apologetic',
    ],
    safeAsciiTerms: [
      'toi loi', 'hoi han', 'an han', 'day dut', 'can rut', 'ay nay',
      'hoi tiec', 'tu trach', 'loi tai minh',
    ],
    score: 30,
    baseWeight: 1.15,
    emoji: '😞',
    cueVi: 'day dứt / tội lỗi',
    cueEn: 'guilt / regret',
  ),

  // 50 — Severe Exhaustion / Burnout / Apathy / Helplessness
  AffectiveCueRule(
    terms: [
      'kiệt sức', 'kiệt quệ', 'kiệt lực', 'cạn năng lượng', 'cạn kiệt',
      'cạn pin', 'sập nguồn', 'hết pin', 'tụt pin', 'hết sạch năng lượng',
      'mệt rã rời', 'mệt lử', 'mệt đừ', 'mệt nhoài', 'mệt xỉu', 'mệt muốn xỉu',
      'mệt muốn chết', 'mệt không thở nổi', 'rã rời', 'vắt kiệt',
      'chán nản', 'chán đời', 'vô cảm', 'thờ ơ', 'bất lực', 'tuyệt vọng',
      'trống rỗng', 'buông xuôi', 'bỏ cuộc', 'muốn bỏ cuộc', 'bế tắc',
      'không muốn làm gì', 'chẳng muốn làm gì', 'chẳng thiết tha',
      'không còn sức', 'hết hơi', 'tê liệt cảm xúc',
      'mất động lực', 'thiếu động lực', 'hết động lực', 'không có động lực',
      'mất năng lượng', 'thiếu năng lượng', 'hết năng lượng', 'tụt năng lượng',
      'mất hy vọng', 'mất niềm tin',
      'burnout', 'burned out', 'burnt out', 'completely exhausted',
      'exhausted', 'exhaustion', 'drained', 'depleted', 'wiped out',
      'dead tired', 'bone tired', 'numb', 'numbness', 'apathy', 'apathetic',
      'hopeless', 'helpless', 'despair', 'desperate', 'empty inside',
      'empty', 'hollow', 'giving up', 'no energy', 'zero energy',
      'out of energy', 'low battery', '😩', '😫', '🥀',
    ],
    safeAsciiTerms: [
      'kiet suc', 'kiet que', 'can nang luong', 'can pin', 'sap nguon',
      'het pin', 'tut pin', 'met ra roi', 'met lu', 'met du', 'met nhoai',
      'met xiu', 'ra roi', 'chan nan', 'chan doi', 'vo cam', 'tho o',
      'bat luc', 'tuyet vong', 'trong rong', 'buong xuoi', 'be tac',
      'khong muon lam gi', 'khong con suc', 'het hoi',
      'mat dong luc', 'thieu dong luc', 'het dong luc',
      'mat nang luong', 'thieu nang luong', 'het nang luong', 'tut nang luong',
      'mat hy vong', 'mat niem tin',
    ],
    score: 50,
    baseWeight: 1.25,
    emoji: '😩',
    cueVi: 'kiệt sức / cạn năng lượng',
    cueEn: 'exhaustion / burnout',
  ),

  // 75 (A) — Everyday Fatigue / Tiredness / Sleepiness / Somatic Drain ("mệt"!)
  AffectiveCueRule(
    terms: [
      'mệt', 'mệt mỏi', 'mệt quá', 'mệt lắm', 'mệt người', 'mệt đầu',
      'mệt tim', 'mệt ghê', 'đuối', 'đuối sức', 'đuối quá',
      'oải', 'uể oải', 'lừ đừ', 'đừ', 'lả', 'lả người', 'yếu người',
      'thiếu sức sống', 'trì trệ', 'nặng nề', 'nặng trĩu', 'nặng đầu',
      'nặng người', 'buồn ngủ', 'ngái ngủ', 'thiếu ngủ', 'mất ngủ',
      'khó ngủ', 'ngủ không ngon', 'thức khuya', 'ngáp', 'hụt hơi',
      'mỏi', 'mỏi người', 'mỏi lưng', 'mỏi cổ', 'mỏi vai', 'mỏi vai gáy',
      'mỏi mắt', 'mỏi chân', 'nhức mỏi', 'ê ẩm', 'đau nhức',
      'ốm', 'bị ốm', 'đang ốm', 'ốm yếu', 'bệnh', 'bị bệnh', 'sốt',
      'bị cảm', 'cảm cúm', 'cảm lạnh', 'viêm họng', 'ho nhiều',
      'đau', 'đau đầu', 'nhức đầu', 'đau nửa đầu', 'đau bụng', 'đau dạ dày',
      'đau lưng', 'chóng mặt', 'hoa mắt', 'choáng váng', 'buồn nôn',
      'tụt huyết áp', 'khó ở', 'không khỏe', 'đói lả',
      'tired', 'fatigued', 'fatigue', 'weary', 'weariness', 'sleepy',
      'drowsy', 'sluggish', 'lethargic', 'lethargy', 'worn out',
      'run down', 'low energy', 'heavy-headed', 'insomnia', 'sleepless',
      'sleep deprived', 'yawning', 'unwell', 'sick', 'ill', 'feverish',
      'headache', 'migraine', 'stomachache', 'backache', 'body ache',
      'aching', 'sore', 'dizzy', 'lightheaded', 'nauseous', 'under the weather',
      '😴', '🥱', '😪', '😮‍💨', '🤒', '🤕', '🤢',
    ],
    safeAsciiTerms: [
      'met', 'met moi', 'met qua', 'met lam', 'met nguoi', 'met dau',
      'duoi', 'duoi suc', 'duoi qua', 'oai', 'ue oai', 'lu du',
      'nang ne', 'nang triu', 'nang dau', 'buon ngu', 'ngai ngu',
      'thieu ngu', 'mat ngu', 'kho ngu', 'thuc khuya', 'hut hoi',
      'moi nguoi', 'moi lung', 'moi co', 'moi vai', 'nhuc moi', 'dau nhuc',
      'bi om', 'dang om', 'om yeu', 'bi benh', 'cam cum', 'cam lanh',
      'dau dau', 'nhuc dau', 'dau bung', 'dau da day', 'dau lung',
      'chong mat', 'hoa mat', 'choang vang', 'buon non', 'tut huyet ap',
    ],
    score: 75,
    baseWeight: 1.15,
    emoji: '😮‍💨',
    cueVi: 'mệt mỏi / suy giảm thể lực',
    cueEn: 'tiredness / somatic fatigue',
  ),

  // 75 (B) — Sadness / Grief / Heartache / Loneliness / Mood Drop
  AffectiveCueRule(
    terms: [
      'buồn', 'buồn bã', 'buồn rầu', 'buồn phiền', 'buồn tủi', 'buồn chán',
      'đau buồn', 'u buồn', 'u sầu', 'sầu', 'rầu', 'rầu rĩ', 'ủ rũ',
      'khóc', 'muốn khóc', 'bật khóc', 'rơi nước mắt', 'nghẹn ngào',
      'tổn thương', 'đau lòng', 'nhói lòng', 'tan nát', 'vỡ vụn',
      'cô đơn', 'cô độc', 'lẻ loi', 'bơ vơ', 'lạc lõng', 'trống trải',
      'trống vắng', 'mất mát', 'chia tay', 'thất tình', 'nhớ nhà',
      'chạnh lòng', 'tủi', 'tủi thân', 'xót xa', 'thất vọng', 'hụt hẫng',
      'tụt mood', 'down mood', 'mất mood', 'tâm trạng', 'suy', 'đang suy',
      'chán', 'nản', 'nản lòng', 'nản chí', 'mất tinh thần', 'xuống tinh thần',
      'tệ', 'tồi tệ', 'tệ quá', 'xui', 'xui xẻo', 'đen đủi', 'khổ',
      'khổ tâm', 'cực khổ', 'khổ cực', 'tủi khổ', 'nặng lòng',
      'sad', 'sadness', 'grief', 'grieving', 'mourning', 'sorrow',
      'sorrowful', 'heartbroken', 'brokenhearted', 'devastated', 'crushed',
      'crying', 'tears', 'tearful', 'weeping', 'sobbing', 'hurt', 'wounded',
      'lonely', 'loneliness', 'isolated', 'alone', 'abandoned', 'rejected',
      'disappointed', 'disappointment', 'let down', 'discouraged',
      'disheartened', 'dejected', 'depressed', 'depressing', 'gloomy',
      'melancholy', 'miserable', 'unhappy', 'upset', 'feeling down',
      'down', 'blue', 'bored', 'bummed', 'awful', 'terrible', 'horrible',
      '😢', '😭', '🥺', '💔', '😞', '😟', '🙁', '☹️',
    ],
    safeAsciiTerms: [
      'buon', 'buon ba', 'buon rau', 'buon tui', 'buon chan', 'dau buon',
      'u buon', 'u sau', 'rau ri', 'u ru', 'khoc', 'muon khoc',
      'ton thuong', 'dau long', 'nhoi long', 'co don', 'co doc', 'le loi',
      'bo vo', 'lac long', 'trong trai', 'mat mat', 'that tinh', 'nho nha',
      'chanh long', 'tui than', 'xot xa', 'that vong', 'hut hang',
      'tut mood', 'mat mood', 'dang suy', 'chan', 'nan', 'nan long',
      'nan chi', 'xuong tinh than', 'toi te', 'xui xeo', 'kho tam',
      'cuc kho', 'kho cuc', 'nang long',
    ],
    score: 75,
    baseWeight: 1.15,
    emoji: '😢',
    cueVi: 'buồn bã / tụt tâm trạng',
    cueEn: 'sadness / low mood',
  ),

  // 100 — Fear / Anxiety / Stress / Work-Study Pressure / Overthinking
  AffectiveCueRule(
    terms: [
      'lo', 'lo lắng', 'lo âu', 'lo quá', 'lo nghĩ', 'sợ', 'sợ hãi',
      'hoảng', 'hoảng sợ', 'hoảng loạn', 'khiếp sợ', 'hãi',
      'hoang mang', 'bất an', 'không yên tâm', 'phấp phỏng', 'nơm nớp',
      'hồi hộp', 'tim đập nhanh', 'run', 'run rẩy', 'khó thở', 'tức ngực',
      'áp lực', 'căng thẳng', 'căng', 'căng não', 'nhức não', 'đau não',
      'stress', 'xì trét', 'overthinking', 'suy nghĩ quá nhiều', 'nghĩ nhiều',
      'thiếu tự tin', 'mất tự tin', 'mất tập trung', 'khó tập trung', 'mất bình tĩnh',
      'rối', 'rối bời', 'rối trí', 'mông lung', 'mơ hồ', 'chênh vênh',
      'mất phương hướng', 'lạc hướng', 'ngợp', 'ngộp', 'choáng ngợp',
      'quá sức', 'bí', 'bí bách', 'tù túng', 'ngột ngạt', 'chật vật',
      'deadline', 'dí deadline', 'ngập việc', 'ngập đầu',
      'fear', 'fearful', 'afraid', 'scared', 'terrified', 'frightened',
      'panic', 'panicking', 'panicked', 'anxious', 'anxiety', 'worried',
      'worry', 'worrying', 'nervous', 'uneasy', 'tense', 'tension',
      'stressed', 'stressful', 'pressure', 'pressured', 'overwhelmed',
      'overwhelming', 'swamped', 'dread', 'insecure', 'uncertain', 'lost',
      'confused', 'stifled', 'suffocated', 'trapped',
      '😰', '😨', '😱', '😓', '😖',
    ],
    safeAsciiTerms: [
      'lo lang', 'lo au', 'lo qua', 'lo nghi', 'so hai', 'hoang so',
      'hoang loan', 'hoang mang', 'bat an', 'hoi hop', 'ap luc',
      'cang thang', 'cang nao', 'nhuc nao', 'xi tret', 'nghi nhieu',
      'roi boi', 'roi tri', 'mong lung', 'chenh venh', 'mat phuong huong',
      'choang ngop', 'qua suc', 'bi bach', 'tu tung', 'ngot ngat',
      'chat vat', 'ngap viec', 'ngap dau',
    ],
    score: 100,
    baseWeight: 1.15,
    emoji: '😰',
    cueVi: 'lo âu / áp lực căng thẳng',
    cueEn: 'anxiety / stress & pressure',
  ),

  // 125 — Desire / Restlessness / Impatience / Envy / Craving
  AffectiveCueRule(
    terms: [
      'bồn chồn', 'sốt ruột', 'nóng ruột', 'nóng lòng', 'nôn nóng',
      'nhấp nhổm', 'không yên', 'thiếu kiên nhẫn', 'thèm', 'khao khát',
      'ham muốn', 'ghen tị', 'ghen', 'đố kỵ', 'so sánh bản thân',
      'tiếc nuối', 'ấm ức', 'chưa thỏa mãn',
      'restless', 'restlessness', 'impatient', 'craving', 'desire',
      'yearning', 'longing', 'jealous', 'jealousy', 'envious', 'envy',
      'greedy', 'obsessed', 'unsatisfied', 'dissatisfied', 'fidgety',
    ],
    safeAsciiTerms: [
      'bon chon', 'sot ruot', 'nong ruot', 'nong long', 'non nong',
      'nhap nhom', 'ham muon', 'ghen ti', 'do ky',
    ],
    score: 125,
    baseWeight: 1.0,
    emoji: '🌊',
    cueVi: 'bồn chồn / sốt ruột',
    cueEn: 'restlessness / craving',
  ),

  // 150 — Anger / Frustration / Irritation / Overwork Annoyance
  AffectiveCueRule(
    terms: [
      'tức', 'tức giận', 'giận', 'giận dữ', 'nổi giận', 'bực', 'bực tức',
      'bực bội', 'bực mình', 'cáu', 'cáu gắt', 'cáu kỉnh', 'quạu', 'quạo',
      'cọc', 'cọc cằn', 'nóng tính', 'nóng máu', 'nóng giận', 'khó chịu',
      'ức', 'ức chế', 'cay', 'cay cú', 'phẫn nộ', 'điên tiết', 'phát điên',
      'muốn nổ tung', 'quá tải', 'phiền', 'phiền phức', 'chướng mắt',
      'ngứa mắt', 'ghét', 'bất mãn', 'mệt đầu vì',
      'angry', 'anger', 'furious', 'enraged', 'livid', 'outraged', 'mad',
      'frustrated', 'frustrating', 'frustration', 'irritated', 'irritating',
      'irritable', 'annoyed', 'annoying', 'agitated', 'aggravated',
      'pissed', 'pissed off', 'fed up', 'sick of', 'resentful', 'bitter',
      'hostile', 'cranky', 'grumpy', 'overloaded', 'overworked',
      '😤', '😠', '😡', '🤬', '😣',
    ],
    safeAsciiTerms: [
      'tuc', 'tuc gian', 'gian du', 'noi gian', 'buc', 'buc tuc',
      'buc boi', 'buc minh', 'cau', 'cau gat', 'quau', 'quao',
      'nong tinh', 'nong mau', 'nong gian', 'kho chiu', 'uc che',
      'cay cu', 'phan no', 'dien tiet', 'phat dien', 'qua tai',
      'phien phuc', 'bat man',
    ],
    score: 150,
    baseWeight: 1.15,
    emoji: '😤',
    cueVi: 'bực bội / ức chế',
    cueEn: 'anger / frustration',
  ),

  // 175 — Pride / Defensiveness / Stubbornness
  AffectiveCueRule(
    terms: [
      'tự cao', 'kiêu ngạo', 'tự ái', 'hiếu thắng', 'cố chấp', 'bảo thủ',
      'khinh thường', 'phòng thủ', 'căng cứng', 'sĩ diện',
      'pride', 'ego', 'arrogant', 'defensive', 'stubborn', 'judgmental',
      'boastful', 'superior',
    ],
    safeAsciiTerms: [
      'tu cao', 'kieu ngao', 'tu ai', 'hieu thang', 'co chap', 'bao thu',
    ],
    score: 175,
    baseWeight: 1.0,
    emoji: '⚡',
    cueVi: 'phòng thủ / tự ái',
    cueEn: 'defensiveness / pride',
  ),

  // ===========================================================================
  // HIGH ENERGY / CONSTRUCTIVE STATES (>= 200)
  // ===========================================================================

  // 200 — Courage / Determination / Resilience / Effort
  AffectiveCueRule(
    terms: [
      'can đảm', 'cố gắng', 'đang cố gắng', 'nỗ lực', 'vượt qua',
      'mạnh mẽ', 'kiên cường', 'kiên trì', 'bền bỉ', 'quyết tâm',
      'dũng cảm', 'tự tin', 'tự tin hơn', 'vững vàng', 'vững tâm',
      'bắt đầu lại', 'đối mặt', 'không bỏ cuộc', 'chịu khó',
      'courage', 'courageous', 'brave', 'bold', 'determined',
      'determination', 'resilient', 'resilience', 'persevering',
      'trying my best', 'trying', 'strong', 'confident', 'steady effort',
      'coping well', '💪', '🌱',
    ],
    safeAsciiTerms: [
      'can dam', 'co gang', 'no luc', 'vuot qua', 'manh me', 'kien cuong',
      'kien tri', 'quyet tam', 'dung cam', 'tu tin', 'vung vang', 'vung tam',
    ],
    score: 200,
    baseWeight: 1.05,
    emoji: '🌱',
    cueVi: 'can đảm / nỗ lực',
    cueEn: 'courage / determination',
  ),

  // 220 — Hope / Optimism / Recovery
  AffectiveCueRule(
    terms: [
      'hy vọng', 'hi vọng', 'lạc quan', 'mong chờ', 'khởi sắc',
      'tích cực hơn', 'đỡ hơn', 'khá hơn', 'tốt hơn rồi', 'có triển vọng',
      'hope', 'hopeful', 'optimistic', 'optimism', 'encouraged',
      'promising', 'looking up', 'getting better', 'feeling better', '🌤',
    ],
    safeAsciiTerms: [
      'hy vong', 'hi vong', 'lac quan', 'khoi sac', 'tich cuc hon',
      'do hon', 'kha hon', 'tot hon roi',
    ],
    score: 220,
    baseWeight: 1.05,
    emoji: '🌤',
    cueVi: 'hy vọng / lạc quan',
    cueEn: 'hope / optimism',
  ),

  // 250 — Neutrality / Calm / Steady / Fine / Healthy Rest
  AffectiveCueRule(
    terms: [
      'bình thường', 'ổn', 'tạm ổn', 'khá ổn', 'ổn định', 'bình thản',
      'nhẹ nhàng', 'thư giãn', 'thoải mái', 'không sao', 'ko sao',
      'dễ thở', 'thư thả', 'thong thả', 'chill', 'êm ả', 'đủ đầy',
      'ngủ ngon', 'khỏe', 'khoẻ', 'khỏe khoắn', 'khỏe hơn',
      'okay', 'ok', 'alright', 'fine', 'decent', 'normal', 'neutral',
      'calm', 'composed', 'relaxed', 'relaxing', 'steady', 'comfortable',
      'cozy', 'rested', 'well rested', 'healthy', 'unbothered', '😌',
    ],
    // Note: never include bare 'on' here so English "on" or Vietnamese "công" never collides!
    safeAsciiTerms: [
      'binh thuong', 'tam on', 'kha on', 'on dinh', 'binh than',
      'nhe nhang', 'thu gian', 'thoai mai', 'khong sao', 'thong tha',
      'ngu ngon', 'khoe', 'khoe khoan', 'khoe hon',
    ],
    score: 250,
    baseWeight: 1.0,
    emoji: '😌',
    cueVi: 'bình thản / thoải mái',
    cueEn: 'calm / comfortable',
  ),

  // 310 — Willingness / Motivation / Vitality / Productivity
  AffectiveCueRule(
    terms: [
      'sẵn lòng', 'sẵn sàng', 'hào hứng', 'nhiệt huyết', 'có động lực', 'động lực',
      'tràn đầy năng lượng', 'đầy năng lượng', 'nạp đầy pin', 'sảng khoái',
      'tươi tỉnh', 'khỏe re', 'hăng hái', 'năng động', 'năng suất',
      'hiệu quả', 'tích cực', 'chủ động', 'cảm hứng', 'đầy cảm hứng',
      'willing', 'willingness', 'motivated', 'motivation', 'eager',
      'ready', 'productive', 'energized', 'energetic', 'recharged',
      'refreshed', 'lively', 'vibrant', 'active', 'inspired', 'driven',
      'enthusiastic', '🌿', '⚡',
    ],
    safeAsciiTerms: [
      'san long', 'san sang', 'hao hung', 'nhiet huyet', 'co dong luc',
      'day nang luong', 'nap day pin', 'sang khoai', 'tuoi tinh',
      'khoe re', 'hang hai', 'nang dong', 'nang suat', 'tich cuc',
      'day cam hung',
    ],
    score: 310,
    baseWeight: 1.1,
    emoji: '🌿',
    cueVi: 'sảng khoái / có động lực',
    cueEn: 'energized / motivated',
  ),

  // 350 — Acceptance / Relief / Inner Balance / Contentment
  AffectiveCueRule(
    terms: [
      'chấp nhận', 'nhẹ lòng', 'nhẹ nhõm', 'nhẹ tênh', 'thanh thản',
      'hài lòng', 'cân bằng', 'buông bỏ', 'an tâm', 'yên tâm', 'dễ chịu',
      'ấm lòng', 'thông cảm', 'bao dung', 'hài hòa', 'hoà hợp',
      'accepting', 'acceptance', 'content', 'contentment', 'satisfied',
      'balanced', 'harmonious', 'at ease', 'relieved', 'relief',
      'forgiving', 'peace of mind', '🌸',
    ],
    safeAsciiTerms: [
      'chap nhan', 'nhe long', 'nhe nhom', 'nhe tenh', 'thanh than',
      'hai long', 'can bang', 'buong bo', 'an tam', 'yen tam', 'de chiu',
      'am long', 'bao dung',
    ],
    score: 350,
    baseWeight: 1.1,
    emoji: '🌸',
    cueVi: 'nhẹ lòng / hài lòng',
    cueEn: 'relieved / content',
  ),

  // 375 — Gratitude / Appreciation
  AffectiveCueRule(
    terms: [
      'biết ơn', 'trân trọng', 'trân quý', 'cảm kích', 'cảm ơn', 'cám ơn',
      'may mắn', 'được yêu thương', 'đáng quý',
      'grateful', 'gratitude', 'thankful', 'thanks', 'blessed',
      'appreciative', 'appreciation', 'fortunate', 'lucky', '🙏',
    ],
    safeAsciiTerms: [
      'biet on', 'tran trong', 'tran quy', 'cam kich', 'cam on', 'may man',
    ],
    score: 375,
    baseWeight: 1.15,
    emoji: '🙏',
    cueVi: 'biết ơn / trân trọng',
    cueEn: 'gratitude / appreciation',
  ),

  // 400 — Reason / Clarity / Focus / Mindfulness
  AffectiveCueRule(
    terms: [
      'tỉnh táo', 'sáng suốt', 'tập trung', 'minh mẫn', 'rõ ràng',
      'hiểu ra', 'thông suốt', 'lý trí', 'điềm tĩnh', 'sâu sắc', 'chánh niệm',
      'clarity', 'clear-headed', 'clear', 'focused', 'sharp', 'mindful',
      'insightful', 'rational', 'wise', 'understanding', 'lucid', '✨',
    ],
    safeAsciiTerms: [
      'tinh tao', 'sang suot', 'tap trung', 'minh man', 'thong suot',
      'diem tinh', 'chanh niem',
    ],
    score: 400,
    baseWeight: 1.1,
    emoji: '✨',
    cueVi: 'tỉnh táo / tập trung',
    cueEn: 'clarity / focus',
  ),

  // 500 — Love / Warmth / Compassion / Connection
  AffectiveCueRule(
    terms: [
      'yêu thương', 'ấm áp', 'tràn đầy tình yêu', 'thương yêu', 'thương',
      'đồng cảm', 'từ bi', 'gắn kết', 'dịu dàng', 'ngọt ngào', 'hạnh phúc ấm áp',
      'yêu', 'đáng yêu',
      'love', 'loving', 'warm', 'warmth', 'affectionate', 'compassionate',
      'compassion', 'empathetic', 'caring', 'tender', 'cherished', 'loved',
      '💗', '💖', '❤️', '🥰', '😍',
    ],
    safeAsciiTerms: [
      'yeu thuong', 'am ap', 'tran day tinh yeu', 'thuong yeu',
      'dong cam', 'tu bi', 'gan ket', 'ngot ngao',
    ],
    score: 500,
    baseWeight: 1.15,
    emoji: '💗',
    cueVi: 'ấm áp / yêu thương',
    cueEn: 'love / warmth',
  ),

  // 540 — Joy / Happiness / Delight / Laughter (includes "buồn cười"!)
  AffectiveCueRule(
    terms: [
      'buồn cười', 'mắc cười', 'cười tươi', 'cười',
      'vui', 'vui vẻ', 'vui tươi', 'vui sướng', 'vui quá', 'hạnh phúc',
      'phấn khởi', 'phấn khích', 'rạng rỡ', 'tuyệt vời', 'tuyệt quá',
      'yêu đời', 'phơi phới', 'sung sướng', 'hân hoan', 'hứng khởi',
      'quá đỉnh', 'tuyệt đỉnh', 'quá đã', 'thích quá',
      'joy', 'joyful', 'joyous', 'happy', 'happiness', 'delighted',
      'excited', 'excitement', 'wonderful', 'amazing', 'fantastic',
      'awesome', 'thrilled', 'cheerful', 'elated', 'ecstatic', 'overjoyed',
      'euphoric', 'great', 'brilliant', 'laughing',
      '☀️', '😊', '😄', '😁', '🥳', '🤩', '🎉',
    ],
    safeAsciiTerms: [
      'buon cuoi', 'mac cuoi', 'cuoi tuoi', 'vui', 'vui ve', 'vui tuoi',
      'vui suong', 'vui qua', 'hanh phuc', 'phan khoi', 'phan khich',
      'rang ro', 'tuyet voi', 'yeu doi', 'phoi phoi', 'sung suong',
      'han hoan', 'hung khoi', 'qua dinh', 'tuyet dinh',
    ],
    score: 540,
    baseWeight: 1.2,
    emoji: '☀️',
    cueVi: 'vui vẻ / hạnh phúc',
    cueEn: 'joy / happiness',
  ),

  // 600 — Peace / Serenity / Stillness
  AffectiveCueRule(
    terms: [
      'bình yên', 'an yên', 'an lạc', 'tĩnh lặng', 'tĩnh tâm',
      'thư thái sâu', 'thư thái', 'yên bình', 'bình an', 'an nhiên',
      'thanh tịnh',
      'peace', 'peaceful', 'serene', 'serenity', 'tranquil', 'tranquility',
      'stillness', 'bliss', 'blissful', 'zen', '🕊',
    ],
    safeAsciiTerms: [
      'binh yen', 'an yen', 'an lac', 'tinh lang', 'tinh tam',
      'thu thai', 'yen binh', 'binh an', 'an nhien', 'thanh tinh',
    ],
    score: 600,
    baseWeight: 1.2,
    emoji: '🕊',
    cueVi: 'bình yên / an nhiên',
    cueEn: 'peace / serenity',
  ),

  // 700 — Enlightenment / Transcendence
  AffectiveCueRule(
    terms: [
      'giác ngộ', 'thăng hoa', 'khai sáng', 'tràn ngập ánh sáng',
      'cảm hứng sâu sắc', 'tỉnh thức',
      'enlightened', 'enlightenment', 'transcendent', 'awakened', 'radiant',
      '🌟',
    ],
    safeAsciiTerms: [
      'giac ngo', 'thang hoa', 'khai sang', 'tinh thuc',
    ],
    score: 700,
    baseWeight: 1.2,
    emoji: '🌟',
    cueVi: 'thăng hoa / tỉnh thức',
    cueEn: 'enlightenment / awakened',
  ),

  // 1000 — Pure Consciousness
  AffectiveCueRule(
    terms: [
      'thuần thức', 'viên mãn tuyệt đối', 'đỉnh cao năng lượng',
      'tuyệt đối trọn vẹn', 'hợp nhất',
      'pure consciousness', 'peak bliss', 'supreme oneness',
    ],
    safeAsciiTerms: [
      'thuan thuc', 'vien man tuyet doi', 'dinh cao nang luong',
    ],
    score: 1000,
    baseWeight: 1.25,
    emoji: '👑',
    cueVi: 'đỉnh cao thuần thức',
    cueEn: 'pure consciousness',
  ),
];
