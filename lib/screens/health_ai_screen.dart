import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/api_config.dart';
import '../i18n/strings.dart';
import '../services/rag_service.dart';
import '../services/voice_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/chibi_3d_view.dart';
import '../widgets/lang_toggle.dart';
import '../widgets/paper_background.dart';
import '../widgets/paper_card.dart';

enum _AiMode { chibi3d, symptoms, assistant }

class _ChatExchange {
  final String question;
  final RagAnswer? response;
  final String? error;
  final bool loading;

  const _ChatExchange({
    required this.question,
    this.response,
    this.error,
    this.loading = false,
  });
}

/// Bilingual (VI / EN) Health Assistant combining:
/// 1. Interactive 3D Chibi Doctor companion (360° rotatable, animated & voice-reactive).
/// 2. Objective prevalence-weighted multi-disease symptom assessment.
/// 3. General Health Assistant Q&A with explicit device microphone permission & TTS voice.
class HealthAiScreen extends StatefulWidget {
  const HealthAiScreen({super.key});

  @override
  State<HealthAiScreen> createState() => _HealthAiScreenState();
}

class _HealthAiScreenState extends State<HealthAiScreen> {
  final _qaCtrl = TextEditingController();
  final _symptomCtrl = TextEditingController();
  final _chibiCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  late final RagService _rag;
  late final VoiceService _voice;

  _AiMode _mode = _AiMode.chibi3d;
  bool? _backendOnline;

  // Voice & Mic permission state
  bool _autoSpeak = true;
  bool _micDialogConfirmed = false;
  String? _voiceBanner;
  String? _speakingId;

  // 3D Doctor companion state (voice-first: chat box reveals after speaking finishes)
  String _activeLangCode = '';
  String _doctorLastUserMsg = '';
  String _doctorLastReply = '';
  String? _llmModelName;
  final List<Map<String, String>> _doctorHistory = [];
  bool _doctorChatUnlocked = false;
  bool _modalOpen = false;
  bool _chibiBusy = false;
  bool _chibiHappyPulse = false;
  bool _chibiAlert = false;
  String? _chibiEmote;
  int _chibiEmoteSeq = 0;

  // Assistant chat state
  final List<_ChatExchange> _exchanges = [];
  bool _sendingQa = false;

  // Symptom checker state
  SymptomCatalog? _catalog;
  String _catalogLang = '';
  bool _loadingCatalog = false;
  String _selectedCategory = 'all';
  final Set<String> _selectedSymptomIds = {};
  String _duration = 'acute_1_3d';
  bool _assessing = false;
  SymptomAssessmentResult? _assessment;
  String? _assessmentError;

  static const _viSampleQuestions = [
    'Làm sao để ngủ ngon hơn và giảm mệt mỏi ban ngày?',
    'Chế độ ăn lành mạnh và uống bao nhiêu nước mỗi ngày?',
    'Bị cảm lạnh, đau họng nhẹ chăm sóc tại nhà thế nào?',
    'Ngưỡng tăng huyết áp là bao nhiêu?',
    'Tôi bị đau đầu mệt mỏi 2 ngày nay có sao không?',
  ];

  static const _enSampleQuestions = [
    'How can I sleep better and reduce daytime fatigue?',
    'What is a balanced healthy diet and daily water intake?',
    'How should I care for a mild cold and sore throat at home?',
    'What is the blood pressure threshold for hypertension?',
    'I have had a headache and fatigue for 2 days, what could it be?',
  ];

  @override
  void initState() {
    super.initState();
    _rag = RagService(baseUrl: ApiConfig.defaultRagBaseUrl);
    _voice = VoiceService(ttsBaseUrl: ApiConfig.defaultRagBaseUrl)
      ..onSpeakingStateChanged = () {
        if (!mounted) return;
        setState(() {
          if (!_voice.isSpeaking) _speakingId = null;
        });
      }
      ..onListeningStateChanged = () {
        if (mounted) setState(() {});
      }
      ..onMicStateChanged = () {
        if (mounted) setState(() {});
      };
    _probeHealth();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final langCode = context.read<AppState>().lang == Lang.en ? 'en' : 'vi';
    if (_catalogLang != langCode && !_loadingCatalog) {
      _loadCatalog(langCode);
    }
  }

  @override
  void dispose() {
    _voice.dispose();
    _qaCtrl.dispose();
    _symptomCtrl.dispose();
    _chibiCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  String get _currentChibiMood {
    if (_voice.isListening) return 'listening';
    if (_voice.isProcessingSpeech || _chibiBusy || _sendingQa || _assessing) {
      return 'thinking';
    }
    if (_voice.isSpeaking) return 'speaking';
    if (_chibiAlert) return 'alert';
    if (_chibiHappyPulse) return 'happy';
    return 'idle';
  }

  Future<void> _probeHealth() async {
    final ok = await _rag.checkHealth();
    final llm = ok ? await _rag.fetchLlmModel() : null;
    if (!mounted) return;
    setState(() {
      _backendOnline = ok;
      _llmModelName = llm;
    });
  }

  Future<void> _loadCatalog(String langCode) async {
    setState(() {
      _loadingCatalog = true;
      _catalogLang = langCode;
    });
    try {
      final cat = await _rag.fetchSymptomCatalog(lang: langCode);
      if (!mounted) return;
      setState(() {
        _catalog = cat;
        _backendOnline = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _catalog ??= _fallbackCatalog(langCode));
    } finally {
      if (mounted) setState(() => _loadingCatalog = false);
    }
  }

  SymptomCatalog _fallbackCatalog(String lang) {
    final en = lang == 'en';
    return SymptomCatalog(
      lang: lang,
      conditionCount: 19,
      categories: [
        SymptomCategory(id: 'general', label: en ? 'General' : 'Toàn thân'),
        SymptomCategory(id: 'head_ent', label: en ? 'Head & ENT' : 'Đầu & TMH'),
        SymptomCategory(
            id: 'respiratory', label: en ? 'Respiratory' : 'Hô hấp'),
        SymptomCategory(id: 'digestive', label: en ? 'Digestive' : 'Tiêu hóa'),
      ],
      symptoms: [
        SymptomItem(
            id: 'fever',
            category: 'general',
            label: en ? 'Fever' : 'Sốt',
            redFlag: false),
        SymptomItem(
            id: 'fatigue',
            category: 'general',
            label: en ? 'Fatigue' : 'Mệt mỏi',
            redFlag: false),
        SymptomItem(
            id: 'headache',
            category: 'head_ent',
            label: en ? 'Headache' : 'Đau đầu',
            redFlag: false),
        SymptomItem(
            id: 'cough_dry',
            category: 'respiratory',
            label: en ? 'Dry cough' : 'Ho khan',
            redFlag: false),
        SymptomItem(
            id: 'heartburn',
            category: 'digestive',
            label: en ? 'Heartburn' : 'Ợ chua',
            redFlag: false),
      ],
    );
  }

  /// Explicitly prompts the user for permission to connect the device microphone,
  /// then triggers the real browser/OS microphone permission dialog.
  Future<bool> _ensureMicPermissionWithDialog(bool vi) async {
    if (_voice.micConnected) return true;

    if (!_micDialogConfirmed) {
      setState(() => _modalOpen = true);
      final allow = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.paper,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.teal.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.mic_rounded,
                    color: AppColors.teal, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  vi
                      ? 'Cho phép kết nối Micro?'
                      : 'Allow Microphone Access?',
                  style: AppText.serif(size: 17, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          content: Text(
            vi
                ? 'Trợ lý Sức khỏe cần quyền truy cập Micro của thiết bị để nghe trực tiếp triệu chứng và câu hỏi của bạn bằng Tiếng Việt hoặc Tiếng Anh.\n\nSau khi bấm "Cho phép", hãy xác nhận hộp thoại quyền Micro của trình duyệt/thiết bị nếu hiện ra.'
                : 'Health Assistant needs access to your device microphone to listen to your symptoms and health questions in English or Vietnamese.\n\nAfter tapping "Allow", confirm the browser or device microphone prompt if it appears.',
            style: AppText.sans(
                size: 12.5, height: 1.5, color: AppColors.textSoft),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                vi ? 'Để sau' : 'Not now',
                style: AppText.sans(size: 12.5, color: AppColors.muted),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.check_rounded, size: 17),
              label: Text(
                vi ? 'Cho phép Micro' : 'Allow Mic',
                style: AppText.sans(
                    size: 12.5, weight: FontWeight.w600, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      );
      if (mounted) setState(() => _modalOpen = false);
      if (allow != true) return false;
      _micDialogConfirmed = true;
    }

    final err = await _voice.requestMicAccess(isVi: vi);
    if (!mounted) return false;
    if (err != null) {
      setState(() => _voiceBanner = err);
      return false;
    }
    setState(() {
      _voiceBanner = vi
          ? 'Đã kết nối Micro thiết bị thành công! Bạn có thể nói ngay bây giờ.'
          : 'Device microphone connected! You can speak now.';
    });
    return true;
  }

  Future<void> _toggleVoiceInput(bool vi) async {
    _voice.unlockAudio();
    if (_voice.isListening) {
      // Stop and immediately submit whatever the user just spoke!
      await _voice.stopListening(submit: true);
      return;
    }
    if (_voice.isProcessingSpeech) return;

    // Show our clear in-app permission prompt once before opening the mic.
    if (!_voice.micConnected && !_micDialogConfirmed) {
      setState(() => _modalOpen = true);
      final allow = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.paper,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.teal.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.mic_rounded,
                    color: AppColors.teal, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  vi
                      ? 'Cho phép kết nối Micro?'
                      : 'Allow Microphone Access?',
                  style: AppText.serif(size: 17, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          content: Text(
            vi
                ? 'Trợ lý Sức khỏe cần quyền truy cập Micro của thiết bị để nghe trực tiếp câu hỏi của bạn bằng Tiếng Việt hoặc Tiếng Anh.\n\nSau khi bấm "Cho phép", hãy xác nhận hộp thoại quyền Micro của trình duyệt nếu hiện ra.'
                : 'Health Assistant needs access to your device microphone to listen to your questions in English or Vietnamese.\n\nAfter tapping "Allow", confirm the browser microphone prompt if it appears.',
            style: AppText.sans(
                size: 12.5, height: 1.5, color: AppColors.textSoft),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                vi ? 'Để sau' : 'Not now',
                style: AppText.sans(size: 12.5, color: AppColors.muted),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.check_rounded, size: 17),
              label: Text(
                vi ? 'Cho phép Micro' : 'Allow Mic',
                style: AppText.sans(
                    size: 12.5, weight: FontWeight.w600, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      );
      if (mounted) setState(() => _modalOpen = false);
      if (allow != true || !mounted) return;
      _micDialogConfirmed = true;
    }

    final targetCtrl = _mode == _AiMode.symptoms
        ? _symptomCtrl
        : _mode == _AiMode.chibi3d
            ? _chibiCtrl
            : _qaCtrl;

    setState(() => _voiceBanner = null);

    await _voice.startListening(
      isVi: vi,
      onResult: (words) {
        if (!mounted) return;
        setState(() {
          targetCtrl.text = words;
          targetCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: targetCtrl.text.length),
          );
        });
      },
      onFinal: (finalText) {
        if (!mounted) return;
        final text = finalText.trim();
        if (text.isEmpty) return;
        if (_mode == _AiMode.symptoms) {
          _symptomCtrl.text = text;
          _runSymptomAssessment(vi);
        } else if (_mode == _AiMode.chibi3d) {
          _chibiCtrl.clear();
          _askChibi3d(vi, text);
        } else {
          _qaCtrl.clear();
          _sendQaQuestion(vi, text);
        }
      },
      onError: (msg) {
        if (!mounted) return;
        setState(() {
          _voiceBanner = msg;
          if (_mode == _AiMode.chibi3d) {
            _doctorChatUnlocked = true;
          }
        });
      },
    );
  }

  Future<void> _showRenameDoctorDialog(bool vi) async {
    final app = context.read<AppState>();
    final ctrl = TextEditingController(text: app.customDoctorName);
    setState(() => _modalOpen = true);
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.teal.withOpacity(0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.edit_rounded,
                  color: AppColors.teal, size: 19),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                vi ? 'Đặt tên bác sĩ của bạn' : 'Name your doctor',
                style: AppText.serif(size: 17, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 32,
          textCapitalization: TextCapitalization.words,
          style: AppText.sans(size: 13.5, color: AppColors.text),
          decoration: InputDecoration(
            hintText: vi
                ? 'Ví dụ: Bác sĩ Linh, An Nhiên...'
                : 'e.g. Dr. Maya, Emma...',
            hintStyle: AppText.sans(size: 12.5, color: AppColors.muted),
            filled: true,
            fillColor: AppColors.canvas,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.teal.withOpacity(0.3)),
            ),
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: Text(
              vi ? 'Mặc định' : 'Reset',
              style: AppText.sans(size: 12.5, color: AppColors.muted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.teal,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              vi ? 'Lưu tên' : 'Save',
              style: AppText.sans(
                  size: 12.5, weight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (mounted) setState(() => _modalOpen = false);
    if (result != null && mounted) {
      await app.setDoctorName(result);
    }
  }

  Future<void> _toggleSpeak(
    String id,
    String text,
    bool vi, {
    VoidCallback? onDone,
  }) async {
    _voice.unlockAudio();
    if (_voice.isSpeaking && _speakingId == id) {
      await _voice.stopSpeaking();
      onDone?.call();
      return;
    }
    setState(() => _speakingId = id);
    await _voice.speak(text, isVi: vi, onDone: onDone);
  }

  void _onChibiEmote(String emote, bool vi) {
    _voice.unlockAudio();
    final docName = context.read<AppState>().doctorDisplayName(isVi: vi);
    final String reply;
    if (emote == 'dance') {
      reply = vi
          ? 'Cố lên nhé! Nhớ uống đủ nước và giữ tinh thần thật thoải mái nha!'
          : 'You got this! Remember to stay hydrated and take good care of yourself!';
    } else if (emote == 'check') {
      reply = vi
          ? 'Hôm nay trong người bạn thấy thế nào? Có đau đầu hay mệt ở đâu không, kể mình nghe nhé.'
          : 'How are you feeling today? Any headache or fatigue you want to share with me?';
    } else {
      reply = vi
          ? 'Xin chào bạn! Mình là $docName. Hôm nay bạn muốn trò chuyện hay hỏi gì về sức khỏe nào?'
          : 'Hello! I am $docName. How are you feeling, or what would you like to talk about today?';
    }
    setState(() {
      _chibiHappyPulse = emote == 'wave' || emote == 'dance';
      _chibiAlert = false;
      _doctorLastReply = reply;
    });
    if (_autoSpeak) {
      _toggleSpeak(
        'doctor_voice',
        reply,
        vi,
        onDone: () {
          if (mounted) setState(() => _doctorChatUnlocked = true);
        },
      );
    } else {
      setState(() => _doctorChatUnlocked = true);
    }
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _chibiHappyPulse = false);
    });
  }

  void _recordDoctorTurn(String userText, String assistantText) {
    if (userText.trim().isNotEmpty) {
      _doctorHistory.add({'role': 'user', 'content': userText.trim()});
    }
    if (assistantText.trim().isNotEmpty) {
      _doctorHistory.add({'role': 'assistant', 'content': assistantText.trim()});
    }
    while (_doctorHistory.length > 12) {
      _doctorHistory.removeAt(0);
    }
  }

  Future<void> _askChibi3d(bool vi, [String? preset]) async {
    final q = (preset ?? _chibiCtrl.text).trim();
    if (q.isEmpty || _chibiBusy) return;
    if (preset == null) _chibiCtrl.clear();

    _voice.unlockAudio();
    FocusScope.of(context).unfocus();
    final docName = context.read<AppState>().doctorDisplayName(isVi: vi);
    final historySnapshot = List<Map<String, String>>.from(_doctorHistory);

    setState(() {
      _chibiBusy = true;
      _chibiAlert = false;
      _voiceBanner = null;
      _doctorLastUserMsg = q;
    });

    try {
      final res = await _rag.ask(
        q,
        lang: vi ? 'vi' : 'en',
        doctorName: docName,
        concise: true,
        history: historySnapshot,
      );
      if (!mounted) return;
      final spoken = res.voiceSummary.isNotEmpty ? res.voiceSummary : res.answer;
      final emote = res.emote;
      _recordDoctorTurn(q, spoken);
      setState(() {
        _backendOnline = true;
        _chibiAlert = res.status == 'safety_redirect' || emote == 'alert';
        _doctorLastReply = spoken;
        if (emote == 'wave' || emote == 'dance' || emote == 'check') {
          _chibiEmote = emote;
          _chibiEmoteSeq++;
          _chibiHappyPulse = emote == 'wave' || emote == 'dance';
        }
      });
      if (_autoSpeak && spoken.isNotEmpty) {
        _toggleSpeak(
          'doctor_voice',
          spoken,
          vi,
          onDone: () {
            if (mounted) setState(() => _doctorChatUnlocked = true);
          },
        );
      } else {
        setState(() => _doctorChatUnlocked = true);
      }
      if (emote == 'wave' || emote == 'dance') {
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _chibiHappyPulse = false);
        });
      }
    } catch (_) {
      if (!mounted) return;
      final local = _localDoctorFallback(q, vi: vi, docName: docName);
      setState(() {
        _backendOnline = false;
        _chibiAlert = local.emote == 'alert';
        _doctorLastReply = local.answer;
        if (local.emote == 'wave' ||
            local.emote == 'dance' ||
            local.emote == 'check') {
          _chibiEmote = local.emote;
          _chibiEmoteSeq++;
          _chibiHappyPulse = local.emote == 'wave' || local.emote == 'dance';
        }
      });
      if (_autoSpeak && local.answer.isNotEmpty) {
        _toggleSpeak(
          'doctor_voice',
          local.answer,
          vi,
          onDone: () {
            if (mounted) setState(() => _doctorChatUnlocked = true);
          },
        );
      } else {
        setState(() => _doctorChatUnlocked = true);
      }
    } finally {
      if (mounted) setState(() => _chibiBusy = false);
    }
  }

  RagAnswer _localDoctorFallback(
    String q, {
    required bool vi,
    required String docName,
  }) {
    final low = q.toLowerCase();
    String ans;
    String emote = 'speak';

    if (RegExp(r'(đau ngực|khó thở|ngất|co giật|cấp cứu|chest pain|shortness of breath|faint|seizure|emergency)')
        .hasMatch(low)) {
      emote = 'alert';
      ans = vi
          ? 'Dấu hiệu bạn nêu có thể cần xử trí y tế sớm. Hãy đến cơ sở y tế gần nhất hoặc gọi cấp cứu 115 để bác sĩ thăm khám trực tiếp ngay nhé.'
          : 'The symptoms you mentioned may need urgent medical care. Please go to the nearest clinic/hospital or call emergency services right away.';
    } else if (RegExp(r'^(xin chào|chào|alo|hello|hi|hey)\b').hasMatch(low)) {
      emote = 'wave';
      ans = vi
          ? 'Xin chào bạn! Mình là $docName. Hôm nay trong người bạn thấy thế nào, kể cho mình nghe nhé?'
          : 'Hello! I am $docName. How are you feeling today? Tell me anything on your mind.';
    } else if (RegExp(r'(cảm ơn|cám ơn|thank|nhảy|dance|dễ thương|giỏi)').hasMatch(low)) {
      emote = 'dance';
      ans = vi
          ? 'Cảm ơn bạn nhiều nha! Nhớ uống đủ nước, nghỉ mắt và giữ tinh thần thoải mái mỗi ngày nhé!'
          : 'Thank you so much! Remember to stay hydrated, rest your eyes, and take gentle care of yourself today!';
    } else if (RegExp(r'(đau đầu|mệt|mỏi|nhức đầu|headache|fatigue|tired)').hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Đau đầu và mệt mỏi thường gặp nhất là do thiếu ngủ, căng thẳng hoặc nhìn màn hình lâu. Bạn hãy uống đủ nước, nghỉ mắt và ngủ đủ giấc; nếu kéo dài nhiều ngày thì nên đi khám.'
          : 'Headache and fatigue are most commonly linked to poor sleep, stress, or screen strain. Try resting, hydrating, and stretching; see a doctor if it persists.';
    } else if (RegExp(r'(ho|sốt|đau họng|cảm|sổ mũi|cough|fever|cold|sore throat)').hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Triệu chứng ho, đau họng hoặc sốt nhẹ phổ biến nhất là cảm lạnh do siêu vi nhẹ. Hãy uống nước ấm, súc miệng nước muối, nghỉ ngơi và đi khám nếu sốt cao kéo dài hơn 3 ngày.'
          : 'A mild cough, sore throat, or low fever is most often a common viral cold. Rest, drink warm fluids, and see a doctor if a high fever lasts over 3 days.';
    } else if (RegExp(r'(căng thẳng|stress|lo lắng|mất ngủ|ngủ|sleep|anxious|stressed)').hasMatch(low)) {
      emote = 'care';
      ans = vi
          ? 'Mình nghe thấy bạn đang hơi căng thẳng. Thử hít sâu 4 giây, thở ra chậm 6 giây vài lần, hạn chế màn hình trước khi ngủ 1 tiếng và uống một ngụm nước ấm nhé.'
          : 'It sounds like things feel stressful. Try slow breathing (inhale 4s, exhale 6s), dim screens an hour before bed, and sip some warm water.';
    } else if (RegExp(r'(huyết áp|blood pressure|hypertension)').hasMatch(low)) {
      ans = vi
          ? 'Ngưỡng tăng huyết áp là từ 140/90 mmHg trở lên khi đo đúng cách ở hai ngày khác nhau. Bạn nên nghỉ yên 5 phút trước khi đo và ăn giảm muối mỗi ngày.'
          : 'Hypertension is defined as blood pressure at or above 140/90 mmHg on two separate days. Rest quietly for 5 minutes before measuring and limit salt intake.';
    } else {
      emote = 'check';
      ans = vi
          ? 'Mình là $docName và luôn sẵn sàng lắng nghe bạn. Bạn có thể kể cụ thể triệu chứng như đau đầu, ho, sốt, mất ngủ hay hỏi về chăm sóc sức khỏe hằng ngày nhé.'
          : 'I am $docName and I am here to help. Tell me any everyday symptoms like headache, cough, fever, or sleep trouble for an objective overview.';
    }

    return RagAnswer(
      status: emote == 'alert' ? 'safety_redirect' : 'answered',
      lang: vi ? 'vi' : 'en',
      answer: ans,
      voiceSummary: ans,
      emote: emote,
      sources: const [],
      safetyNotice: vi
          ? 'Thông tin tham khảo sức khỏe, không thay thế chẩn đoán của bác sĩ.'
          : 'Educational health reference only; not a medical diagnosis.',
      latencyMs: 1,
      mode: 'offline_companion',
    );
  }

  SymptomAssessmentResult _localSymptomFallback({
    required List<String> symptomIds,
    required String freeText,
    required bool vi,
  }) {
    final text = '${symptomIds.join(' ')} $freeText'.toLowerCase();
    final isResp = RegExp(r'(cough|fever|ho|sốt|họng|mũi|cảm)').hasMatch(text);
    final isDigest = RegExp(r'(heartburn|ợ|bụng|tiêu hóa|nôn|stomach|nausea)').hasMatch(text);

    final top = isResp
        ? ConditionAssessment(
            id: 'common_cold',
            name: vi
                ? 'Cảm lạnh thông thường / Viêm hô hấp trên nhẹ'
                : 'Common Cold / Mild Upper Respiratory Virus',
            baseRate: vi ? 'Rất phổ biến' : 'Very common',
            likelihoodBand: 'high',
            likelihoodLabel: vi
                ? 'Phù hợp cao · Nguyên nhân thường gặp'
                : 'Strong match · Common primary-care cause',
            matchedSymptoms: symptomIds.isNotEmpty
                ? symptomIds
                : [vi ? 'Triệu chứng hô hấp nhẹ' : 'Mild respiratory symptoms'],
            summary: vi
                ? 'Nguyên nhân phổ biến nhất của ho nhẹ, đau họng, sổ mũi hoặc sốt nhẹ; đa số tự hồi phục sau 5–7 ngày.'
                : 'Most frequent everyday cause of cough, sore throat, or low fever; usually resolves within 5–7 days.',
            selfCare: vi
                ? 'Uống nhiều nước ấm, nghỉ ngơi đủ giấc và súc miệng nước muối sinh lý.'
                : 'Drink warm fluids, rest well, and gargle with warm salt water.',
            whenToSeeDoctor: vi
                ? 'Đi khám nếu sốt cao trên 38,5°C kéo dài hơn 3 ngày hoặc có khó thở.'
                : 'See a doctor if fever stays high over 3 days or breathing feels hard.',
          )
        : isDigest
            ? ConditionAssessment(
                id: 'mild_gerd',
                name: vi
                    ? 'Trào ngược dạ dày / Rối loạn tiêu hóa nhẹ'
                    : 'Mild Acid Reflux / Indigestion',
                baseRate: vi ? 'Phổ biến' : 'Common',
                likelihoodBand: 'high',
                likelihoodLabel: vi
                    ? 'Phù hợp cao · Nguyên nhân thường gặp'
                    : 'Strong match · Common primary-care cause',
                matchedSymptoms: symptomIds.isNotEmpty
                    ? symptomIds
                    : [vi ? 'Triệu chứng tiêu hóa nhẹ' : 'Mild digestive symptoms'],
                summary: vi
                    ? 'Thường liên quan tới ăn muộn, đồ cay dầu mỡ, cà phê hoặc căng thẳng.'
                    : 'Commonly linked to late meals, spicy/fatty food, caffeine, or stress.',
                selfCare: vi
                    ? 'Chia nhỏ bữa ăn, tránh nằm ngay sau ăn 2–3 giờ và uống đủ nước.'
                    : 'Eat smaller meals, avoid lying down for 2–3 hours after eating, and stay hydrated.',
                whenToSeeDoctor: vi
                    ? 'Đi khám nếu đau bụng dữ dội, nôn kéo dài hoặc không đỡ sau 1–2 tuần.'
                    : 'See a doctor for severe abdominal pain or symptoms lasting over 1–2 weeks.',
              )
            : ConditionAssessment(
                id: 'tension_fatigue',
                name: vi
                    ? 'Đau đầu căng thẳng / Mệt mỏi do thiếu ngủ & áp lực'
                    : 'Tension Headache / Sleep & Stress-Related Fatigue',
                baseRate: vi ? 'Rất phổ biến' : 'Very common',
                likelihoodBand: 'high',
                likelihoodLabel: vi
                    ? 'Phù hợp cao · Nguyên nhân thường gặp'
                    : 'Strong match · Common primary-care cause',
                matchedSymptoms: symptomIds.isNotEmpty
                    ? symptomIds
                    : [vi ? 'Đau đầu / Mệt mỏi' : 'Headache / Fatigue'],
                summary: vi
                    ? 'Nguyên nhân phổ biến nhất của đau đầu âm ỉ, mỏi vai gáy và uể oải hằng ngày.'
                    : 'Most common everyday cause of dull headache, neck tension, and tiredness.',
                selfCare: vi
                    ? 'Ngủ đủ giấc, nghỉ mắt định kỳ, uống đủ nước và giãn cơ cổ vai.'
                    : 'Prioritise sleep, take screen breaks, hydrate well, and stretch your neck/shoulders.',
                whenToSeeDoctor: vi
                    ? 'Đi khám nếu đau đầu tăng dần nhiều tuần hoặc kèm sốt cao/nhìn mờ.'
                    : 'See a doctor if headaches worsen over weeks or come with high fever/vision changes.',
              );

    return SymptomAssessmentResult(
      status: 'assessed',
      lang: vi ? 'vi' : 'en',
      urgency: 'self_care',
      urgencyLabel: vi
          ? 'Chăm sóc tại nhà & theo dõi 3–5 ngày'
          : 'Home Care & Monitor for 3–5 Days',
      urgencyAdvice: vi
          ? 'Ưu tiên theo dõi các nguyên nhân phổ biến và tự hồi phục trước.'
          : 'Prioritise common, self-limiting causes first.',
      detectedSymptoms: top.matchedSymptoms,
      redFlags: const [],
      objectiveNote: vi
          ? 'Đánh giá khách quan ưu tiên các nguyên nhân phổ biến hằng ngày trước, không suy diễn gây hoang mang sang bệnh hiếm hay ung thư.'
          : 'Objective overview prioritising common everyday causes first instead of jumping alarmingly to rare diseases or cancer.',
      disclaimer: vi
          ? 'Kết quả chỉ nhằm tham khảo giáo dục sức khỏe, không thay thế chẩn đoán của bác sĩ.'
          : 'For health education reference only; not a clinical diagnosis.',
      assessments: [top],
      voiceSummary: '${top.name}. ${top.selfCare}',
      latencyMs: 1,
    );
  }

  Future<void> _runSymptomAssessment(bool vi) async {
    if (_assessing) return;
    final freeText = _symptomCtrl.text.trim();
    if (_selectedSymptomIds.isEmpty && freeText.isEmpty) {
      setState(() {
        _assessmentError = vi
            ? 'Hãy chọn ít nhất 1 triệu chứng hoặc nhập/nói biểu hiện của bạn.'
            : 'Select at least one symptom chip or type/speak your symptoms.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _assessing = true;
      _assessmentError = null;
      _voiceBanner = null;
    });

    try {
      final res = await _rag.assessSymptoms(
        symptomIds: _selectedSymptomIds.toList(),
        freeText: freeText,
        duration: _duration,
        lang: vi ? 'vi' : 'en',
      );
      if (!mounted) return;
      setState(() {
        _backendOnline = true;
        _assessment = res;
        _chibiAlert = res.urgency == 'urgent_emergency';
      });
      _scrollToBottom();
      if (_autoSpeak && res.voiceSummary.isNotEmpty) {
        _toggleSpeak('symptom_latest', res.voiceSummary, vi);
      }
    } catch (_) {
      if (!mounted) return;
      final local = _localSymptomFallback(
        symptomIds: _selectedSymptomIds.toList(),
        freeText: freeText,
        vi: vi,
      );
      setState(() {
        _backendOnline = false;
        _assessment = local;
        _assessmentError = null;
      });
      _scrollToBottom();
    } finally {
      if (mounted) setState(() => _assessing = false);
    }
  }

  Future<void> _sendQaQuestion(bool vi, [String? preset]) async {
    final q = (preset ?? _qaCtrl.text).trim();
    if (q.isEmpty || _sendingQa) return;
    if (preset == null) _qaCtrl.clear();

    FocusScope.of(context).unfocus();
    setState(() {
      _sendingQa = true;
      _voiceBanner = null;
      _exchanges.add(_ChatExchange(question: q, loading: true));
    });
    _scrollToBottom();

    try {
      final res = await _rag.ask(q, lang: vi ? 'vi' : 'en');
      if (!mounted) return;
      final idx = _exchanges.length - 1;
      setState(() {
        _backendOnline = true;
        _exchanges[idx] = _ChatExchange(question: q, response: res);
      });
      if (_autoSpeak && res.answer.isNotEmpty) {
        final spoken =
            res.voiceSummary.isNotEmpty ? res.voiceSummary : res.answer;
        _toggleSpeak('qa_$idx', spoken, vi);
      }
    } catch (_) {
      if (!mounted) return;
      final docName = context.read<AppState>().doctorDisplayName(isVi: vi);
      final local = _localDoctorFallback(q, vi: vi, docName: docName);
      setState(() {
        _backendOnline = false;
        _exchanges[_exchanges.length - 1] =
            _ChatExchange(question: q, response: local);
      });
    } finally {
      if (mounted) setState(() => _sendingQa = false);
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vi = app.lang == Lang.vi;
    final desiredLang = vi ? 'vi' : 'en';
    final doctorName = app.doctorDisplayName(isVi: vi);

    if (_activeLangCode.isNotEmpty && _activeLangCode != desiredLang) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _voice.stopSpeaking();
        _voice.stopListening(submit: false);
        setState(() {
          _activeLangCode = desiredLang;
          _doctorLastUserMsg = '';
          _doctorLastReply = '';
          _doctorHistory.clear();
          _voiceBanner = null;
        });
      });
    } else if (_activeLangCode.isEmpty) {
      _activeLangCode = desiredLang;
    }

    if (_catalogLang != desiredLang && !_loadingCatalog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _catalogLang != desiredLang && !_loadingCatalog) {
          _loadCatalog(desiredLang);
        }
      });
    }

    return PaperBackground(
      tint: const Color(0xFFEAF3EC),
      blob: AppColors.tealSoft,
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(vi, doctorName),
            _buildModeSwitch(vi),
            if (_voice.isListening || _voice.isProcessingSpeech)
              _buildListeningBanner(vi),
            if (_voiceBanner != null) _buildVoiceNoticeBanner(),
            Expanded(
              child: _mode == _AiMode.chibi3d
                  ? _buildChibi3dView(vi, doctorName)
                  : _mode == _AiMode.symptoms
                      ? _buildSymptomView(vi)
                      : _buildAssistantChatView(vi),
            ),
            if (_mode == _AiMode.assistant) _buildQaInputBar(vi),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool vi, String doctorName) {
    final micOk = _voice.micConnected;
    final statusColor = _backendOnline == true
        ? AppColors.teal
        : _backendOnline == false
            ? AppColors.pink
            : AppColors.muted;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.teal.withOpacity(0.32)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/chibi_doctor.png', fit: BoxFit.contain),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vi ? 'Trợ lý Sức khỏe' : 'Health Assistant',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.serif(size: 18.5, weight: FontWeight.w600),
                ),
                GestureDetector(
                  onTap: () => _showRenameDoctorDialog(vi),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          doctorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(
                            size: 11,
                            weight: FontWeight.w600,
                            color: AppColors.teal,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.edit_rounded,
                          size: 11.5, color: AppColors.teal),
                      const SizedBox(width: 3),
                      Text(
                        vi ? 'Đổi tên' : 'Rename',
                        style: AppText.sans(
                          size: 10,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_voice.isSpeaking) _voice.stopSpeaking();
                      setState(() => _autoSpeak = !_autoSpeak);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(5.5),
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        color: (_autoSpeak ? AppColors.teal : AppColors.muted2)
                            .withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: (_autoSpeak ? AppColors.teal : AppColors.muted2)
                              .withOpacity(0.35),
                        ),
                      ),
                      child: Icon(
                        _autoSpeak
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        size: 14,
                        color: _autoSpeak ? AppColors.teal : AppColors.muted,
                      ),
                    ),
                  ),
                  const LangToggle(),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => _ensureMicPermissionWithDialog(vi),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        color: (micOk ? AppColors.teal : AppColors.lavender)
                            .withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: (micOk ? AppColors.teal : AppColors.lavender)
                              .withOpacity(0.38),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            micOk ? Icons.mic_rounded : Icons.mic_none_rounded,
                            size: 11,
                            color: micOk ? AppColors.teal : AppColors.lavender,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            micOk
                                ? (vi ? 'Micro OK' : 'Mic On')
                                : (vi ? 'Kết nối Mic' : 'Allow Mic'),
                            style: AppText.sans(
                              size: 9.5,
                              weight: FontWeight.w600,
                              color:
                                  micOk ? AppColors.teal : AppColors.lavender,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _probeHealth,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: statusColor.withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5.5,
                            height: 5.5,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _backendOnline == true
                                ? (_llmModelName != null ? 'AI+' : 'AI')
                                : 'Off',
                            style: AppText.sans(
                              size: 9.5,
                              weight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitch(bool vi) {
    Widget tabBtn(_AiMode mode, IconData icon, String label) {
      final active = _mode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (_mode == mode) return;
            _voice.stopListening(submit: false);
            setState(() {
              _mode = mode;
              _voiceBanner = null;
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 7.5, horizontal: 4),
            decoration: BoxDecoration(
              color: active ? AppColors.teal : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 14,
                    color: active ? Colors.white : AppColors.textSoft),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.sans(
                      size: 10.8,
                      weight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? Colors.white : AppColors.textSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 7),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.teal.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            tabBtn(
              _AiMode.chibi3d,
              Icons.face_retouching_natural_rounded,
              vi ? 'Bác sĩ của bạn' : 'Your Doctor',
            ),
            tabBtn(
              _AiMode.symptoms,
              Icons.fact_check_outlined,
              vi ? 'Triệu chứng' : 'Symptoms',
            ),
            tabBtn(
              _AiMode.assistant,
              Icons.health_and_safety_outlined,
              vi ? 'Hỏi đáp' : 'Health Q&A',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListeningBanner(bool vi) {
    final live = _voice.liveTranscript.trim();
    final processing = _voice.isProcessingSpeech;
    final level = _voice.inputLevel.clamp(0.08, 1.0);
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 7),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: (processing ? AppColors.gold : AppColors.pink).withOpacity(0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              (processing ? AppColors.gold : AppColors.pink).withOpacity(0.42),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                processing ? Icons.hourglass_top_rounded : Icons.mic_rounded,
                size: 17,
                color: processing ? AppColors.gold : AppColors.pink,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  processing
                      ? (vi
                          ? 'Đang chuyển giọng nói thành chữ...'
                          : 'Recognising your voice...')
                      : live.isNotEmpty
                          ? (vi ? 'Bạn nói: "$live"' : 'You said: "$live"')
                          : (vi
                              ? 'Đang nghe (Tiếng Việt)... Nói xong dừng 1,5 giây hoặc bấm Gửi.'
                              : 'Listening (English)... Pause 1.5s or tap Send when done.'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    size: 11.2,
                    weight: FontWeight.w600,
                    color: processing ? AppColors.gold : AppColors.pink,
                  ),
                ),
              ),
              if (!processing)
                TextButton(
                  onPressed: () => _voice.stopListening(submit: true),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    vi ? 'Gửi' : 'Send',
                    style: AppText.sans(
                      size: 11.5,
                      weight: FontWeight.w700,
                      color: AppColors.pink,
                    ),
                  ),
                ),
            ],
          ),
          if (!processing) ...[
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: level,
                minHeight: 3.5,
                backgroundColor: AppColors.pink.withOpacity(0.16),
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.pink),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVoiceNoticeBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 7),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.gold.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.gold),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              _voiceBanner!,
              style: AppText.sans(size: 10.8, color: AppColors.textSoft),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _voiceBanner = null),
            child: const Icon(Icons.close, size: 15, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  // ==================== 1. VOICE-FIRST "YOUR DOCTOR" 3D MODE ====================

  Widget _buildChibi3dView(bool vi, String doctorName) {
    final isTalkingOrBusy = _voice.isSpeaking ||
        _chibiBusy ||
        _voice.isListening ||
        _voice.isProcessingSpeech;
    final showChatBox = _doctorChatUnlocked && !isTalkingOrBusy;
    final voiceLabel = _voice.activeVoiceLabel(isVi: vi);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Column(
        children: [
          // Hero 3D Doctor stage — clean, spacious, minimal text
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stageHeight = constraints.maxHeight.clamp(240.0, 440.0);
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4A6B53).withOpacity(0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Chibi3dView(
                    mood: _currentChibiMood,
                    lang: vi ? 'vi' : 'en',
                    doctorName: doctorName,
                    interactive: !_modalOpen,
                    emote: _chibiEmote,
                    emoteSeq: _chibiEmoteSeq,
                    height: stageHeight,
                    onTap: () => _onChibiEmote('wave', vi),
                    onEmote: (e) => _onChibiEmote(e, vi),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // Compact live voice caption (shows what user just said + natural AI doctor reply)
          if (_doctorLastReply.isNotEmpty || _doctorLastUserMsg.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.paper,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: (_chibiAlert ? AppColors.pink : AppColors.teal)
                      .withOpacity(0.28),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_doctorLastUserMsg.isNotEmpty) ...[
                          Text(
                            vi
                                ? 'Bạn: $_doctorLastUserMsg'
                                : 'You: $_doctorLastUserMsg',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.sans(
                              size: 10.6,
                              weight: FontWeight.w600,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 3),
                        ],
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 82),
                          child: SingleChildScrollView(
                            child: Text(
                              _chibiBusy && _doctorLastReply.isEmpty
                                  ? (vi
                                      ? '$doctorName đang suy nghĩ...'
                                      : '$doctorName is thinking...')
                                  : _doctorLastReply,
                              style: AppText.sans(
                                size: 12.2,
                                height: 1.42,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_doctorLastReply.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _toggleSpeak(
                        'doctor_voice',
                        _doctorLastReply,
                        vi,
                        onDone: () {
                          if (mounted) {
                            setState(() => _doctorChatUnlocked = true);
                          }
                        },
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: (_voice.isSpeaking
                                  ? AppColors.pink
                                  : AppColors.teal)
                              .withOpacity(0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _voice.isSpeaking
                              ? Icons.stop_rounded
                              : Icons.volume_up_rounded,
                          size: 16,
                          color: _voice.isSpeaking
                              ? AppColors.pink
                              : AppColors.teal,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 9),
          ],

          // Speak-first controls: while 3D Doctor speaks -> clean voice focus;
          // once she finishes speaking -> reveal chat input box to ask questions!
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: showChatBox
                ? PaperCard(
                    key: const ValueKey('doctor_chat_box'),
                    padding: const EdgeInsets.fromLTRB(9, 8, 9, 8),
                    radius: 16,
                    child: Row(
                      children: [
                        _buildMicButton(vi),
                        const SizedBox(width: 7),
                        Expanded(
                          child: TextField(
                            controller: _chibiCtrl,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _askChibi3d(vi),
                            style:
                                AppText.sans(size: 12.5, color: AppColors.text),
                            decoration: InputDecoration(
                              hintText: vi
                                  ? 'Hỏi $doctorName...'
                                  : 'Ask $doctorName...',
                              hintStyle: AppText.sans(
                                  size: 11.8, color: AppColors.muted),
                              filled: true,
                              fillColor: AppColors.canvas,
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                    color: AppColors.teal.withOpacity(0.25)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                    color: AppColors.teal.withOpacity(0.25)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                    color: AppColors.teal, width: 1.3),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Material(
                          color: _chibiBusy ? AppColors.muted2 : AppColors.teal,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            onTap: _chibiBusy ? null : () => _askChibi3d(vi),
                            borderRadius: BorderRadius.circular(14),
                            child: const Padding(
                              padding: EdgeInsets.all(11),
                              child: Icon(Icons.send_rounded,
                                  color: Colors.white, size: 19),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    key: const ValueKey('doctor_voice_focus'),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _voice.isSpeaking
                                  ? () async {
                                      await _voice.stopSpeaking();
                                      if (mounted) {
                                        setState(
                                            () => _doctorChatUnlocked = true);
                                      }
                                    }
                                  : _voice.isProcessingSpeech || _chibiBusy
                                      ? null
                                      : () => _toggleVoiceInput(vi),
                              icon: Icon(
                                _voice.isSpeaking
                                    ? Icons.stop_rounded
                                    : _voice.isListening
                                        ? Icons.send_rounded
                                        : _voice.isProcessingSpeech
                                            ? Icons.hourglass_top_rounded
                                            : Icons.mic_rounded,
                                size: 20,
                              ),
                              label: Text(
                                _voice.isSpeaking
                                    ? (vi
                                        ? '$doctorName đang nói · Dừng'
                                        : '$doctorName is speaking · Stop')
                                    : _voice.isProcessingSpeech
                                        ? (vi
                                            ? 'Đang nhận diện giọng nói...'
                                            : 'Recognising voice...')
                                        : _chibiBusy
                                            ? (vi
                                                ? '$doctorName đang trả lời...'
                                                : '$doctorName is replying...')
                                            : _voice.isListening
                                                ? (vi
                                                    ? 'Đang nghe · Bấm để gửi'
                                                    : 'Listening · Tap to send')
                                                : (vi
                                                    ? 'Nói với $doctorName'
                                                    : 'Speak to $doctorName'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.sans(
                                  size: 13,
                                  weight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _voice.isSpeaking ||
                                        _voice.isListening
                                    ? AppColors.pink
                                    : AppColors.teal,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                elevation: 0,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: AppColors.paper,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              onTap: () {
                                _voice.unlockAudio();
                                if (_voice.isSpeaking) {
                                  _voice.stopSpeaking();
                                }
                                setState(() => _doctorChatUnlocked = true);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: AppColors.teal.withOpacity(0.28)),
                                ),
                                child: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 20,
                                  color: AppColors.teal,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        vi
                            ? 'Giọng $voiceLabel · Nói xong sẽ mở khung chat'
                            : 'Voice: $voiceLabel · Chat opens after speaking',
                        style:
                            AppText.sans(size: 10.2, color: AppColors.muted),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ==================== 2. OBJECTIVE SYMPTOM CHECKER MODE ====================

  Widget _buildSymptomView(bool vi) {
    final cat = _catalog;
    final visibleSymptoms = cat == null
        ? const <SymptomItem>[]
        : (_selectedCategory == 'all'
            ? cat.symptoms
            : cat.symptoms
                .where((s) => s.category == _selectedCategory)
                .toList());

    return ListView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
      children: [
        PaperCard(
          accent: AppColors.teal,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          radius: 15,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.balance_rounded,
                  size: 18, color: AppColors.teal),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  vi
                      ? 'Đánh giá khách quan theo tần suất thực tế (19 nhóm bệnh phổ biến): ưu tiên nguyên nhân thường gặp và dễ xử trí trước, không suy diễn gây hoang mang sang ung thư.'
                      : 'Objective prevalence-weighted overview (19 primary-care conditions): prioritises common, manageable causes first instead of jumping alarmingly to cancer.',
                  style: AppText.sans(
                    size: 11.2,
                    height: 1.42,
                    color: AppColors.textSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        PaperCard(
          padding: const EdgeInsets.all(13),
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      vi
                          ? 'Mô tả bằng chữ hoặc giọng nói:'
                          : 'Describe by typing or voice:',
                      style: AppText.sans(
                        size: 11.5,
                        weight: FontWeight.w600,
                        color: AppColors.textSoft,
                      ),
                    ),
                  ),
                  if (_selectedSymptomIds.isNotEmpty)
                    GestureDetector(
                      onTap: () => setState(() {
                        _selectedSymptomIds.clear();
                        _assessment = null;
                      }),
                      child: Text(
                        vi
                            ? 'Xóa (${_selectedSymptomIds.length})'
                            : 'Clear (${_selectedSymptomIds.length})',
                        style: AppText.sans(
                          size: 11,
                          weight: FontWeight.w600,
                          color: AppColors.pink,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _symptomCtrl,
                      maxLines: 2,
                      minLines: 1,
                      style: AppText.sans(size: 12.5, color: AppColors.text),
                      decoration: InputDecoration(
                        hintText: vi
                            ? 'VD: Đau đầu, mệt mỏi, ợ chua 2 ngày nay...'
                            : 'e.g. Headache, fatigue, sore throat for 2 days...',
                        hintStyle:
                            AppText.sans(size: 12, color: AppColors.muted),
                        filled: true,
                        fillColor: AppColors.canvas,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: BorderSide(
                              color: AppColors.teal.withOpacity(0.25)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: BorderSide(
                              color: AppColors.teal.withOpacity(0.25)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: const BorderSide(
                              color: AppColors.teal, width: 1.3),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildMicButton(vi),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    vi ? 'Thời gian:' : 'Duration:',
                    style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w600,
                        color: AppColors.muted),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _durationPill(
                            'acute_1_3d', vi ? '1–3 ngày' : '1–3 days'),
                        _durationPill(
                            'subacute_4_14d', vi ? '4–14 ngày' : '4–14 days'),
                        _durationPill(
                            'chronic_over_2w', vi ? '> 2 tuần' : '> 2 weeks'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (cat != null) ...[
                SizedBox(
                  height: 30,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _catChip('all', vi ? 'Tất cả' : 'All'),
                      ...cat.categories.map((c) => _catChip(c.id, c.label)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: visibleSymptoms.map((s) {
                    final selected = _selectedSymptomIds.contains(s.id);
                    final accent = s.redFlag ? AppColors.pink : AppColors.teal;
                    return GestureDetector(
                      onTap: () => setState(() {
                        if (selected) {
                          _selectedSymptomIds.remove(s.id);
                        } else {
                          _selectedSymptomIds.add(s.id);
                        }
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: selected
                              ? accent
                              : (s.redFlag
                                  ? AppColors.pink.withOpacity(0.08)
                                  : AppColors.canvas),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? accent
                                : accent.withOpacity(s.redFlag ? 0.45 : 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (s.redFlag)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Icon(
                                  Icons.warning_amber_rounded,
                                  size: 13,
                                  color: selected ? Colors.white : AppColors.pink,
                                ),
                              ),
                            Text(
                              s.label,
                              style: AppText.sans(
                                size: 11,
                                weight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: selected ? Colors.white : AppColors.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      _assessing ? null : () => _runSymptomAssessment(vi),
                  icon: _assessing
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.analytics_outlined, size: 18),
                  label: Text(
                    vi
                        ? 'Đánh giá triệu chứng khách quan'
                        : 'Run Objective Assessment',
                    style: AppText.sans(
                      size: 13,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (_assessmentError != null) ...[
          const SizedBox(height: 10),
          PaperCard(
            accent: AppColors.pink,
            padding: const EdgeInsets.all(12),
            child: Text(
              _assessmentError!,
              style: AppText.sans(size: 12, color: AppColors.pink),
            ),
          ),
        ],

        if (_assessment != null) ...[
          const SizedBox(height: 12),
          _buildSymptomResult(_assessment!, vi),
        ],
      ],
    );
  }

  Widget _durationPill(String value, String label) {
    final active = _duration == value;
    return GestureDetector(
      onTap: () => setState(() => _duration = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.lavender : AppColors.canvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? AppColors.lavender
                : AppColors.lavender.withOpacity(0.3),
          ),
        ),
        child: Text(
          label,
          style: AppText.sans(
            size: 10.5,
            weight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? Colors.white : AppColors.textSoft,
          ),
        ),
      ),
    );
  }

  Widget _catChip(String id, String label) {
    final active = _selectedCategory == id;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = id),
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.text : AppColors.canvas,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppText.sans(
            size: 10.5,
            weight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? Colors.white : AppColors.textSoft,
          ),
        ),
      ),
    );
  }

  Widget _buildSymptomResult(SymptomAssessmentResult res, bool vi) {
    final Color urgencyColor;
    final IconData urgencyIcon;
    switch (res.urgency) {
      case 'urgent_emergency':
        urgencyColor = const Color(0xFFB83B2E);
        urgencyIcon = Icons.emergency_rounded;
        break;
      case 'soon_24_48h':
        urgencyColor = AppColors.pink;
        urgencyIcon = Icons.schedule_rounded;
        break;
      case 'routine_clinic':
        urgencyColor = AppColors.gold;
        urgencyIcon = Icons.local_hospital_outlined;
        break;
      default:
        urgencyColor = AppColors.teal;
        urgencyIcon = Icons.check_circle_outline_rounded;
    }

    final isSpeakingThis = _voice.isSpeaking && _speakingId == 'symptom_latest';

    return PaperCard(
      accent: urgencyColor,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(urgencyIcon, size: 19, color: urgencyColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  res.urgencyLabel,
                  style: AppText.sans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: urgencyColor,
                  ),
                ),
              ),
              if (res.voiceSummary.isNotEmpty)
                GestureDetector(
                  onTap: () =>
                      _toggleSpeak('symptom_latest', res.voiceSummary, vi),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isSpeakingThis ? AppColors.pink : AppColors.teal)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSpeakingThis
                              ? Icons.stop_rounded
                              : Icons.volume_up_rounded,
                          size: 14,
                          color:
                              isSpeakingThis ? AppColors.pink : AppColors.teal,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isSpeakingThis
                              ? (vi ? 'Dừng' : 'Stop')
                              : (vi ? 'Nghe' : 'Listen'),
                          style: AppText.sans(
                            size: 10.5,
                            weight: FontWeight.w600,
                            color: isSpeakingThis
                                ? AppColors.pink
                                : AppColors.teal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            res.urgencyAdvice,
            style: AppText.sans(size: 12, height: 1.45, color: AppColors.text),
          ),
          if (res.detectedSymptoms.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: res.detectedSymptoms
                  .map((s) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          s,
                          style: AppText.sans(
                              size: 10, color: AppColors.textSoft),
                        ),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.teal.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              res.objectiveNote,
              style: AppText.sans(
                size: 11.5,
                height: 1.45,
                color: AppColors.textSoft,
              ),
            ),
          ),
          if (res.assessments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              vi
                  ? 'Các khả năng phổ biến cần cân nhắc:'
                  : 'Most common possibilities to consider:',
              style: AppText.sans(
                size: 12,
                weight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            ...res.assessments.map((c) => _buildConditionCard(c, vi)),
          ],
          if (res.disclaimer.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              res.disclaimer,
              style: AppText.sans(
                size: 10.2,
                height: 1.4,
                style: FontStyle.italic,
                color: AppColors.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConditionCard(ConditionAssessment c, bool vi) {
    final bandColor = c.likelihoodBand == 'high'
        ? AppColors.teal
        : c.likelihoodBand == 'moderate'
            ? AppColors.gold
            : AppColors.muted;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.canvas.withOpacity(0.75),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: bandColor.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: bandColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  c.likelihoodLabel,
                  style: AppText.sans(
                    size: 9.8,
                    weight: FontWeight.w600,
                    color: bandColor,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                c.baseRate,
                style: AppText.sans(size: 9.8, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            c.name,
            style: AppText.sans(
              size: 12.8,
              weight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            c.summary,
            style: AppText.sans(
                size: 11.5, height: 1.42, color: AppColors.textSoft),
          ),
          const SizedBox(height: 5),
          Text(
            '${vi ? "Triệu chứng khớp: " : "Matched: "}${c.matchedSymptoms.join(", ")}',
            style: AppText.sans(
                size: 10.5, weight: FontWeight.w600, color: AppColors.teal),
          ),
          const SizedBox(height: 4),
          Text(
            '${vi ? "• Chăm sóc an toàn: " : "• Safe self-care: "}${c.selfCare}',
            style:
                AppText.sans(size: 11, height: 1.4, color: AppColors.textSoft),
          ),
          const SizedBox(height: 2),
          Text(
            '${vi ? "• Khi nào đi khám: " : "• See a doctor if: "}${c.whenToSeeDoctor}',
            style: AppText.sans(size: 11, height: 1.4, color: AppColors.pink),
          ),
        ],
      ),
    );
  }

  // ==================== 3. HEALTH ASSISTANT CHAT MODE ====================

  Widget _buildAssistantChatView(bool vi) {
    final samples = vi ? _viSampleQuestions : _enSampleQuestions;
    return ListView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      children: [
        PaperCard(
          accent: AppColors.teal,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          radius: 15,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.health_and_safety_outlined,
                  size: 18, color: AppColors.teal),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  vi
                      ? 'Trợ lý Sức khỏe song ngữ Anh–Việt: giải đáp giấc ngủ, dinh dưỡng, chăm sóc cảm lạnh, huyết áp, đường huyết và đánh giá triệu chứng khách quan kèm giọng nói.'
                      : 'Bilingual Health Assistant: helps with sleep, nutrition, mild cold care, blood pressure, diabetes guidance, and objective symptom orientation with voice support.',
                  style: AppText.sans(
                    size: 11.2,
                    height: 1.42,
                    color: AppColors.textSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          vi ? 'Gợi ý hỏi nhanh (1 chạm):' : 'Quick health prompts:',
          style: AppText.sans(
              size: 11.5, weight: FontWeight.w600, color: AppColors.muted),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: samples
              .map((q) => InkWell(
                    onTap: _sendingQa ? null : () => _sendQaQuestion(vi, q),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.paper,
                        borderRadius: BorderRadius.circular(999),
                        border:
                            Border.all(color: AppColors.teal.withOpacity(0.28)),
                      ),
                      child: Text(
                        q,
                        style: AppText.sans(size: 11.2, color: AppColors.text),
                      ),
                    ),
                  ))
              .toList(),
        ),
        const SizedBox(height: 12),
        if (_exchanges.isEmpty)
          PaperCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(Icons.record_voice_over_rounded,
                    size: 28, color: AppColors.teal.withOpacity(0.85)),
                const SizedBox(height: 8),
                Text(
                  vi
                      ? 'Trò chuyện cùng Trợ lý Sức khỏe'
                      : 'Chat with your Health Assistant',
                  textAlign: TextAlign.center,
                  style: AppText.serif(size: 16.5, weight: FontWeight.w600),
                ),
                const SizedBox(height: 5),
                Text(
                  vi
                      ? 'Nhập câu hỏi hoặc bấm nút Micro bên dưới (sẽ hỏi quyền Micro của thiết bị) để hỏi bằng giọng nói Tiếng Việt hoặc Tiếng Anh.'
                      : 'Type below or tap the Microphone button (you will be asked to grant device mic access) to speak in English or Vietnamese.',
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                      size: 12, height: 1.45, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ..._exchanges.asMap().entries.map(
              (entry) => _buildQaExchange(entry.key, entry.value, vi),
            ),
      ],
    );
  }

  Widget _buildQaExchange(int index, _ChatExchange ex, bool vi) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.82,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.lavender.withOpacity(0.16),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(4),
                ),
                border: Border.all(color: AppColors.lavender.withOpacity(0.28)),
              ),
              child: Text(
                ex.question,
                style: AppText.sans(
                    size: 12.5, weight: FontWeight.w500, color: AppColors.text),
              ),
            ),
          ),
          const SizedBox(height: 7),
          if (ex.loading)
            PaperCard(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.teal),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    vi
                        ? 'Trợ lý Sức khỏe đang tìm thông tin…'
                        : 'Health Assistant is checking guidance…',
                    style: AppText.sans(size: 12, color: AppColors.muted),
                  ),
                ],
              ),
            )
          else if (ex.error != null)
            PaperCard(
              accent: AppColors.pink,
              padding: const EdgeInsets.all(13),
              child: Text(ex.error!,
                  style: AppText.sans(size: 12, color: AppColors.pink)),
            )
          else if (ex.response != null)
            _buildQaAnswerCard('qa_$index', ex.response!, vi),
        ],
      ),
    );
  }

  Widget _buildQaAnswerCard(String cardId, RagAnswer res, bool vi) {
    final Color badgeColor;
    final String badgeText;
    if (res.mode == 'objective_symptom_assistant') {
      badgeColor = AppColors.teal;
      badgeText = vi ? 'Đánh giá khách quan' : 'Objective Overview';
    } else if (res.status == 'answered') {
      badgeColor = AppColors.teal;
      badgeText = vi ? 'Tư vấn có nguồn' : 'Verified Guidance';
    } else if (res.status == 'safety_redirect') {
      badgeColor = AppColors.pink;
      badgeText = vi ? 'Giới hạn an toàn / Chuyển tuyến' : 'Safety boundary';
    } else {
      badgeColor = AppColors.gold;
      badgeText = vi ? 'Cần thêm thông tin' : 'More context needed';
    }

    final speakingThis = _voice.isSpeaking && _speakingId == cardId;

    return PaperCard(
      accent: badgeColor,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  style: AppText.sans(
                      size: 10.2, weight: FontWeight.w600, color: badgeColor),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => _toggleSpeak(cardId, res.answer, vi),
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(
                    speakingThis
                        ? Icons.stop_circle_outlined
                        : Icons.volume_up_rounded,
                    size: 18,
                    color: speakingThis ? AppColors.pink : AppColors.teal,
                  ),
                ),
              ),
              Text(
                '${res.latencyMs.toStringAsFixed(1)} ms',
                style: AppText.sans(size: 10.2, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            res.answer,
            style: AppText.sans(size: 12.5, height: 1.5, color: AppColors.text),
          ),
          if (res.sources.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(color: AppColors.muted3.withOpacity(0.5), height: 1),
            const SizedBox(height: 8),
            Text(
              vi
                  ? 'Nguồn tham khảo (${res.sources.length}):'
                  : 'References (${res.sources.length}):',
              style: AppText.sans(
                  size: 11,
                  weight: FontWeight.w600,
                  color: AppColors.textSoft),
            ),
            const SizedBox(height: 5),
            ...res.sources.map((src) => Container(
                  margin: const EdgeInsets.only(bottom: 5),
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.canvas.withOpacity(0.75),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: AppColors.teal.withOpacity(0.18)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '[${src.index}] ${src.sourceId} · ${src.publisher} (${src.year})',
                              style: AppText.sans(
                                  size: 10.5,
                                  weight: FontWeight.w600,
                                  color: AppColors.teal),
                            ),
                          ),
                          Text('sim=${src.score.toStringAsFixed(2)}',
                              style: AppText.sans(
                                  size: 9.8, color: AppColors.muted)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${src.title} — ${src.section}',
                        style: AppText.sans(
                            size: 10.8, color: AppColors.textSoft),
                      ),
                    ],
                  ),
                )),
          ],
          if (res.safetyNotice.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              res.safetyNotice,
              style: AppText.sans(
                size: 10.2,
                height: 1.4,
                style: FontStyle.italic,
                color: AppColors.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMicButton(bool vi) {
    final listening = _voice.isListening;
    return Material(
      color: listening ? AppColors.pink : AppColors.lavender.withOpacity(0.18),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _toggleVoiceInput(vi),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Icon(
            listening ? Icons.stop_rounded : Icons.mic_rounded,
            color: listening ? Colors.white : AppColors.lavender,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildQaInputBar(bool vi) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        border: Border(
          top: BorderSide(color: AppColors.muted3.withOpacity(0.4)),
        ),
      ),
      child: Row(
        children: [
          _buildMicButton(vi),
          const SizedBox(width: 7),
          Expanded(
            child: TextField(
              controller: _qaCtrl,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendQaQuestion(vi),
              style: AppText.sans(size: 13, color: AppColors.text),
              decoration: InputDecoration(
                hintText: vi
                    ? 'Hỏi Trợ lý Sức khỏe bằng chữ hoặc giọng nói...'
                    : 'Ask Health Assistant by typing or voice...',
                hintStyle: AppText.sans(size: 12, color: AppColors.muted),
                filled: true,
                fillColor: AppColors.canvas,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: AppColors.teal.withOpacity(0.25)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: AppColors.teal.withOpacity(0.25)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      const BorderSide(color: AppColors.teal, width: 1.4),
                ),
              ),
            ),
          ),
          const SizedBox(width: 7),
          Material(
            color: _sendingQa ? AppColors.muted2 : AppColors.teal,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: _sendingQa ? null : () => _sendQaQuestion(vi),
              borderRadius: BorderRadius.circular(14),
              child: const Padding(
                padding: EdgeInsets.all(11),
                child: Icon(Icons.send_rounded, color: Colors.white, size: 19),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
