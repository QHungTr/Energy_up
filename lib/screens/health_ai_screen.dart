import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/api_config.dart';
import '../i18n/strings.dart';
import '../models/chat_conversation.dart';
import '../services/emotion_analyzer.dart';
import '../services/rag_service.dart';
import '../services/voice_service.dart';
import '../services/web_speech.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/chibi_3d_view.dart';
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
  final VoiceService? voiceService;
  final RagService? ragService;

  const HealthAiScreen({
    super.key,
    this.voiceService,
    this.ragService,
  });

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
  bool _micHandsFree = false;
  bool _handsFreeVi = true;
  Timer? _handsFreeIdleTimer;
  static const _kHandsFreeTimeout = Duration(seconds: 15);
  String? _voiceBanner;
  String? _speakingId;
  int _offlineTurn = 0;

  bool get _canReachRagBackend {
    final low = ApiConfig.defaultRagBaseUrl.toLowerCase();
    if (WebSpeechBridge.isPublicHttps &&
        (low.startsWith('http://localhost') ||
            low.startsWith('http://127.0.0.1'))) {
      return false;
    }
    return true;
  }

  // 3D Doctor companion state (voice-first: chat box reveals after speaking finishes)
  String _activeLangCode = '';
  String _doctorLastUserMsg = '';
  String _doctorLastReply = '';
  String? _llmModelName;
  String? _activeDoctorConversationId;
  String? _activeAssistantConversationId;
  final List<Map<String, String>> _doctorHistory = [];
  bool _doctorChatUnlocked = false;
  bool _modalOpen = false;
  bool _chibiBusy = false;
  bool _chibiHappyPulse = false;
  bool _chibiAlert = false;
  CompanionEmotion _chibiEmotion = CompanionEmotion.neutral;
  Timer? _emotionResetTimer;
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
    _rag = widget.ragService ?? RagService(baseUrl: ApiConfig.defaultRagBaseUrl);
    _voice = widget.voiceService ?? VoiceService(ttsBaseUrl: ApiConfig.defaultRagBaseUrl);
    _autoSpeak = context.read<AppState>().autoSpeakEnabled;
    _voice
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
    _emotionResetTimer?.cancel();
    _handsFreeIdleTimer?.cancel();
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
    if (_chibiAlert || _chibiEmotion == CompanionEmotion.alert) return 'alert';
    if (_chibiEmotion != CompanionEmotion.neutral) {
      return _chibiEmotion.wireKey;
    }
    if (_chibiHappyPulse) return 'happy';
    return 'idle';
  }

  void _setCompanionEmotion(
    CompanionEmotion next, {
    Duration hold = const Duration(seconds: 7),
    bool triggerEmote = true,
  }) {
    _emotionResetTimer?.cancel();
    final key = next.wireKey;
    final hasEmoteAnim = triggerEmote &&
        (key == 'dance' ||
            key == 'happy' ||
            key == 'cry' ||
            key == 'sad' ||
            key == 'love' ||
            key == 'surprise' ||
            key == 'check' ||
            key == 'wave');
    setState(() {
      _chibiEmotion = next;
      _chibiAlert = next == CompanionEmotion.alert;
      _chibiHappyPulse =
          next == CompanionEmotion.dance || next == CompanionEmotion.joy;
      if (hasEmoteAnim) {
        _chibiEmote = key == 'happy' ? 'dance' : key;
        _chibiEmoteSeq++;
      }
    });
    if (next != CompanionEmotion.neutral) {
      _emotionResetTimer = Timer(hold, () {
        if (!mounted) return;
        setState(() {
          _chibiEmotion = CompanionEmotion.neutral;
          _chibiHappyPulse = false;
          _chibiAlert = false;
        });
      });
    }
  }

  Future<void> _probeHealth() async {
    if (!_canReachRagBackend) {
      if (mounted) setState(() => _backendOnline = false);
      return;
    }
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
    if (!_canReachRagBackend) {
      if (!mounted) return;
      setState(() {
        _catalog = _fallbackCatalog(langCode);
        _loadingCatalog = false;
      });
      return;
    }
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
        SymptomCategory(id: 'musculo', label: en ? 'Joints & Nerves' : 'Cơ khớp & Thần kinh'),
        SymptomCategory(id: 'head_ent', label: en ? 'Head & ENT' : 'Đầu & TMH'),
        SymptomCategory(
            id: 'respiratory', label: en ? 'Respiratory' : 'Hô hấp'),
        SymptomCategory(id: 'digestive', label: en ? 'Digestive' : 'Tiêu hóa'),
      ],
      symptoms: [
        SymptomItem(
            id: 'knee_joint_ache',
            category: 'musculo',
            label: en ? 'Knee / joint ache' : 'Mỏi gối / đau khớp',
            redFlag: false),
        SymptomItem(
            id: 'hand_numbness',
            category: 'musculo',
            label: en ? 'Hand / foot numbness' : 'Tê tay / tê chân',
            redFlag: false),
        SymptomItem(
            id: 'neck_back_strain',
            category: 'musculo',
            label: en ? 'Neck / back strain' : 'Mỏi cổ vai gáy / lưng',
            redFlag: false),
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
  /// triggering getUserMedia SYNCHRONOUSLY inside the tap so iPhone Safari allows it!
  Future<bool> _ensureMicPermissionWithDialog(bool vi) async {
    if (_voice.micConnected) return true;

    Future<String?>? pendingReq;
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
              onPressed: () {
                // Start getUserMedia SYNCHRONOUSLY inside user tap for iOS Safari!
                pendingReq = _voice.requestMicAccess(isVi: vi);
                Navigator.of(ctx).pop(true);
              },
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

    final err = await (pendingReq ?? _voice.requestMicAccess(isVi: vi));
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

  void _armHandsFreeIdleTimer() {
    _handsFreeIdleTimer?.cancel();
    if (!_micHandsFree) return;
    _handsFreeIdleTimer = Timer(_kHandsFreeTimeout, () {
      if (!mounted || !_micHandsFree) return;
      _micHandsFree = false;
      unawaited(_voice.stopListening(submit: false));
      setState(() {
        _voiceBanner = _handsFreeVi
            ? 'Đã tự tắt mic sau 15 giây im lặng. Bấm mic để bật lại nhé!'
            : 'Mic paused after 15s of silence. Tap mic to resume.';
      });
    });
  }

  void _cancelHandsFreeIdleTimer() {
    _handsFreeIdleTimer?.cancel();
    _handsFreeIdleTimer = null;
  }

  void _disableHandsFree({String? banner}) {
    _cancelHandsFreeIdleTimer();
    _micHandsFree = false;
    if (banner != null && mounted) {
      setState(() => _voiceBanner = banner);
    }
  }

  void _resumeHandsFreeAfterReply(bool vi) {
    if (!mounted || !_micHandsFree || _modalOpen) return;
    Future.delayed(const Duration(milliseconds: 220), () {
      if (!mounted ||
          !_micHandsFree ||
          _modalOpen ||
          _voice.isSpeaking ||
          _voice.isListening ||
          _chibiBusy ||
          _sendingQa ||
          _assessing) {
        return;
      }
      _handsFreeVi = vi;
      _armHandsFreeIdleTimer();
      unawaited(_beginListenSession(vi, resetIdleTimer: true));
    });
  }

  Future<void> _beginListenSession(
    bool vi, {
    required bool resetIdleTimer,
  }) async {
    if (_voice.isProcessingSpeech) return;
    _handsFreeVi = vi;
    if (resetIdleTimer && _micHandsFree) {
      _armHandsFreeIdleTimer();
    }

    final targetCtrl = _mode == _AiMode.symptoms
        ? _symptomCtrl
        : _mode == _AiMode.chibi3d
            ? _chibiCtrl
            : _qaCtrl;

    var lastErrorCode = '';

    // Invoke startListening SYNCHRONOUSLY before any await so iOS Safari keeps user activation!
    final listenFuture = _voice.startListening(
      isVi: vi,
      onResult: (words) {
        if (!mounted) return;
        if (words.trim().isNotEmpty && _micHandsFree) {
          _armHandsFreeIdleTimer();
        }
        setState(() {
          targetCtrl.text = words;
          targetCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: targetCtrl.text.length),
          );
          if (_mode == _AiMode.chibi3d && words.trim().isNotEmpty) {
            final liveEmotion = ConversationEmotionAnalyzer.analyzeTurn(
              userText: words,
              recentHistory: _doctorHistory,
            );
            if (liveEmotion != CompanionEmotion.neutral) {
              _chibiEmotion = liveEmotion;
            }
          }
        });
      },
      onFinal: (finalText) {
        if (!mounted) return;
        _cancelHandsFreeIdleTimer();
        final text = finalText.trim();
        if (text.isEmpty) {
          if (_micHandsFree) {
            _armHandsFreeIdleTimer();
          }
          return;
        }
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
      onErrorCode: (code) {
        lastErrorCode = code.toLowerCase();
      },
      onError: (msg) {
        if (!mounted) return;
        final isTransientSilence = lastErrorCode == 'no-speech' ||
            lastErrorCode == 'speech_timeout' ||
            lastErrorCode == 'aborted';
        if (_micHandsFree &&
            isTransientSilence &&
            (_handsFreeIdleTimer?.isActive ?? false)) {
          // Browser STT ended early due to pause, but 15s window is still open -> auto-resume silently!
          Future.delayed(const Duration(milliseconds: 120), () {
            if (!mounted ||
                !_micHandsFree ||
                _modalOpen ||
                _voice.isSpeaking ||
                _voice.isListening ||
                _chibiBusy ||
                _sendingQa ||
                _assessing) {
              return;
            }
            unawaited(_beginListenSession(_handsFreeVi, resetIdleTimer: false));
          });
          return;
        }
        _disableHandsFree();
        setState(() {
          _voiceBanner = msg;
          if (_mode == _AiMode.chibi3d) {
            _doctorChatUnlocked = true;
          }
        });
      },
    );
    if (mounted && _voiceBanner != null) {
      setState(() => _voiceBanner = null);
    }
    await listenFuture;
  }

  /// Starts or stops 1-tap continuous hands-free voice input synchronously inside the tap gesture
  /// (critical for iPhone/iPad Safari webkitSpeechRecognition!).
  Future<void> _toggleVoiceInput(bool vi) async {
    if (_micHandsFree || _voice.isListening) {
      final hasWords = _voice.liveTranscript.trim().isNotEmpty;
      _disableHandsFree();
      setState(() {});
      await _voice.stopListening(submit: hasWords);
      return;
    }
    if (_voice.isProcessingSpeech) return;

    setState(() {
      _micHandsFree = true;
      _handsFreeVi = vi;
      _voiceBanner = null;
    });
    await _beginListenSession(vi, resetIdleTimer: true);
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
    final app = context.read<AppState>();
    final docName = app.doctorDisplayName(isVi: vi);
    final rawUser = app.user?.name.trim() ?? '';
    final friendName = rawUser.isNotEmpty ? rawUser : (vi ? 'bạn' : 'my friend');
    final String reply;
    final CompanionEmotion nextEmotion;
    if (emote == 'dance') {
      nextEmotion = CompanionEmotion.dance;
      reply = vi
          ? 'Yay! Vui quá nè $friendName ơi! Cố lên nha, nhớ uống chút nước ấm, thả lỏng vai rồi giữ nụ cười thật tươi nhé!'
          : 'Yay, you got this, $friendName! Keep smiling, sip some water, relax your shoulders, and celebrate yourself today!';
    } else if (emote == 'cry' || emote == 'sad') {
      nextEmotion = CompanionEmotion.cry;
      reply = vi
          ? '$friendName ơi, nếu hôm nay có chuyện làm bạn tủi thân hay muốn khóc thì cứ tựa vào mình một chút nhé. Mình ở đây lặng lẽ nghe và thương bạn lắm.'
          : '$friendName, if today feels heavy or makes you want to cry, it is completely okay. I am right here feeling with you and listening gently.';
    } else if (emote == 'frustrated' || emote == 'angry') {
      nextEmotion = CompanionEmotion.frustrated;
      reply = vi
          ? '$friendName ơi, làm việc quá sức làm bạn bực tức và kiệt năng lượng rồi đúng không? Tạm đặt công việc xuống 5 phút uống ngụm nước mát và hít sâu xả hơi cùng mình nha!'
          : 'Working non-stop really wears you down and makes everything feel frustrating, $friendName! Step back for five minutes, sip some water, and breathe with me.';
    } else if (emote == 'worried' || emote == 'anxious') {
      nextEmotion = CompanionEmotion.worried;
      reply = vi
          ? 'Mình thấy $friendName đang có điều lo lắng trong lòng nè... Đừng ôm một mình nhé, kể mình nghe xem điều gì đang làm bạn bất an để hai đứa cùng gỡ từ từ nào!'
          : 'I can feel you carrying a lot of worry right now, $friendName. Do not carry it alone—tell me what is making you anxious and we will untangle it together.';
    } else if (emote == 'love') {
      nextEmotion = CompanionEmotion.love;
      reply = vi
          ? 'Thương $friendName nhiều lắm nha! Lúc nào cần người tâm sự hay chia sẻ niềm vui nỗi buồn cứ gọi mình nhé.'
          : 'Sending warm care to you, $friendName! Anytime you want to share your joys or worries, I am right here.';
    } else if (emote == 'check') {
      nextEmotion = CompanionEmotion.check;
      reply = vi
          ? 'Hôm nay trong người $friendName thấy sao rồi? Có chỗ nào mỏi, tê hay chuyện gì nặng lòng không, kể mình nghe để mình cùng gỡ rối nhé.'
          : 'How is your body and heart feeling today, $friendName? Any aches or anything on your mind—tell me and we will figure it out together.';
    } else {
      nextEmotion = CompanionEmotion.love;
      reply = vi
          ? 'Chào $friendName nha! Mình là $docName, bạn đồng hành của bạn đây. Hôm nay bạn vui hay buồn, kể mình nghe chuyện gì nào?'
          : 'Hey $friendName! I am $docName, your everyday companion. How are you feeling today—happy, tired, or anything on your mind?';
    }
    _setCompanionEmotion(nextEmotion, hold: const Duration(seconds: 6), triggerEmote: false);
    setState(() {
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

  Future<void> _saveTurnToHistory({
    required bool isDoctorMode,
    required String doctorName,
    required bool vi,
    required String userText,
    required String assistantText,
    String emote = '',
    String modelMode = '',
  }) async {
    if (!mounted) return;
    final app = context.read<AppState>();
    final conv = await app.appendAiChatTurn(
      conversationId:
          isDoctorMode ? _activeDoctorConversationId : _activeAssistantConversationId,
      mode: isDoctorMode ? 'chibi3d' : 'assistant',
      doctorName: doctorName,
      lang: vi ? 'vi' : 'en',
      userMessage: userText,
      assistantMessage: assistantText,
      emote: emote,
      modelMode: modelMode,
    );
    if (!mounted) return;
    setState(() {
      if (isDoctorMode) {
        _activeDoctorConversationId = conv.id;
      } else {
        _activeAssistantConversationId = conv.id;
      }
    });
  }

  void _startNewConversation(_AiMode targetMode) {
    _disableHandsFree();
    _voice.stopSpeaking();
    _voice.stopListening(submit: false);
    setState(() {
      _voiceBanner = null;
      if (targetMode == _AiMode.assistant) {
        _activeAssistantConversationId = null;
        _exchanges.clear();
      } else {
        _mode = _AiMode.chibi3d;
        _activeDoctorConversationId = null;
        _doctorHistory.clear();
        _doctorLastUserMsg = '';
        _doctorLastReply = '';
        _chibiAlert = false;
        _doctorChatUnlocked = true;
      }
    });
  }

  void _openConversation(ChatConversation conv, bool vi) {
    _voice.stopSpeaking();
    _voice.stopListening(submit: false);

    if (conv.mode == 'assistant') {
      final restored = <_ChatExchange>[];
      String? pendingQuestion;
      for (final msg in conv.messages) {
        if (msg.isUser) {
          if (pendingQuestion != null) {
            restored.add(_ChatExchange(question: pendingQuestion));
          }
          pendingQuestion = msg.content;
        } else {
          final q = pendingQuestion ?? (vi ? '(Tiếp tục)' : '(Follow-up)');
          pendingQuestion = null;
          restored.add(
            _ChatExchange(
              question: q,
              response: RagAnswer(
                status: 'answered',
                lang: conv.lang,
                answer: msg.content,
                voiceSummary: msg.content,
                emote: msg.emote.isNotEmpty ? msg.emote : 'speak',
                sources: const [],
                safetyNotice: '',
                latencyMs: 0,
                mode: msg.modelMode.isNotEmpty ? msg.modelMode : 'history',
              ),
            ),
          );
        }
      }
      if (pendingQuestion != null) {
        restored.add(_ChatExchange(question: pendingQuestion));
      }

      setState(() {
        _mode = _AiMode.assistant;
        _activeAssistantConversationId = conv.id;
        _exchanges
          ..clear()
          ..addAll(restored);
        _voiceBanner = null;
      });
      _scrollToBottom();
      return;
    }

    final restoredHistory = conv.messages
        .map((m) => {'role': m.role, 'content': m.content})
        .toList();
    String lastUser = '';
    String lastAi = '';
    for (final m in conv.messages.reversed) {
      if (lastAi.isEmpty && !m.isUser) lastAi = m.content;
      if (lastUser.isEmpty && m.isUser) lastUser = m.content;
      if (lastAi.isNotEmpty && lastUser.isNotEmpty) break;
    }

    final lastMsg = conv.messages.isNotEmpty ? conv.messages.last : null;
    final restoredEmotion = lastMsg != null
        ? ConversationEmotionAnalyzer.analyzeTurn(
            userText: lastUser,
            assistantReply: lastAi,
            serverEmote: lastMsg.emote,
            recentHistory: restoredHistory,
          )
        : CompanionEmotion.neutral;

    setState(() {
      _mode = _AiMode.chibi3d;
      _activeDoctorConversationId = conv.id;
      _doctorHistory
        ..clear()
        ..addAll(restoredHistory);
      _doctorLastUserMsg = lastUser;
      _doctorLastReply = lastAi;
      _chibiEmotion = restoredEmotion;
      _doctorChatUnlocked = true;
      _chibiAlert = restoredEmotion == CompanionEmotion.alert;
      _voiceBanner = null;
    });
  }

  String _formatConvTimestamp(DateTime dt, bool vi) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final dd = local.day.toString().padLeft(2, '0');
    final mo = local.month.toString().padLeft(2, '0');
    final now = DateTime.now();
    final sameDay = local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    if (sameDay) {
      return vi ? '$hh:$mm · Hôm nay' : '$hh:$mm · Today';
    }
    return '$hh:$mm · $dd/$mo/${local.year}';
  }

  Future<void> _showConversationHistorySheet(bool vi) async {
    setState(() => _modalOpen = true);
    String filter = 'all';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final app = ctx.watch<AppState>();
            final allConvs = app.chatConversations;
            final visible = filter == 'all'
                ? allConvs
                : allConvs.where((c) => c.mode == filter).toList();
            final activeId = _mode == _AiMode.assistant
                ? _activeAssistantConversationId
                : _activeDoctorConversationId;

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (_, listCtrl) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.muted2.withOpacity(0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.teal.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.forum_outlined,
                              color: AppColors.teal, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                vi
                                    ? 'Lịch sử trò chuyện AI'
                                    : 'AI Conversation History',
                                style: AppText.serif(
                                    size: 18, weight: FontWeight.w600),
                              ),
                              Row(
                                children: [
                                  Icon(
                                    app.isAuthenticated
                                        ? Icons.cloud_done_rounded
                                        : Icons.phone_android_rounded,
                                    size: 12.5,
                                    color: app.isAuthenticated
                                        ? AppColors.teal
                                        : AppColors.gold,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      app.isAuthenticated
                                          ? (vi
                                              ? 'Đã đồng bộ lịch sử theo từng cuộc trò chuyện'
                                              : 'Synced per conversation to cloud')
                                          : (vi
                                              ? 'Lưu trên thiết bị · Đăng nhập để đồng bộ'
                                              : 'Saved on device · Sign in to sync'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.sans(
                                        size: 10.8,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (app.isAuthenticated)
                          IconButton(
                            tooltip: vi ? 'Đồng bộ dữ liệu' : 'Sync data',
                            onPressed: app.syncing
                                ? null
                                : () => app.syncWithCloud(),
                            icon: app.syncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.teal,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded,
                                    color: AppColors.teal, size: 20),
                          ),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(sheetCtx).pop();
                            _startNewConversation(
                              _mode == _AiMode.assistant
                                  ? _AiMode.assistant
                                  : _AiMode.chibi3d,
                            );
                          },
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(
                            vi ? 'Mới' : 'New',
                            style: AppText.sans(
                                size: 11.5,
                                weight: FontWeight.w600,
                                color: Colors.white),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.teal,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 7),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _historyFilterChip(
                            label: vi
                                ? 'Tất cả (${allConvs.length})'
                                : 'All (${allConvs.length})',
                            selected: filter == 'all',
                            onTap: () => setSheetState(() => filter = 'all'),
                          ),
                          const SizedBox(width: 7),
                          _historyFilterChip(
                            label: vi
                                ? 'Bác sĩ 3D (${allConvs.where((c) => c.mode == 'chibi3d').length})'
                                : '3D Doctor (${allConvs.where((c) => c.mode == 'chibi3d').length})',
                            selected: filter == 'chibi3d',
                            onTap: () =>
                                setSheetState(() => filter = 'chibi3d'),
                          ),
                          const SizedBox(width: 7),
                          _historyFilterChip(
                            label: vi
                                ? 'Trợ lý AI (${allConvs.where((c) => c.mode == 'assistant').length})'
                                : 'Assistant (${allConvs.where((c) => c.mode == 'assistant').length})',
                            selected: filter == 'assistant',
                            onTap: () =>
                                setSheetState(() => filter = 'assistant'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.chat_bubble_outline_rounded,
                                        size: 36,
                                        color:
                                            AppColors.muted2.withOpacity(0.7)),
                                    const SizedBox(height: 10),
                                    Text(
                                      vi
                                          ? 'Chưa có cuộc trò chuyện nào được lưu.\nHãy hỏi bác sĩ AI một câu để tự động lưu lịch sử!'
                                          : 'No saved conversations yet.\nAsk the AI doctor a question to start saving history!',
                                      textAlign: TextAlign.center,
                                      style: AppText.sans(
                                        size: 12.5,
                                        height: 1.5,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              controller: listCtrl,
                              itemCount: visible.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 9),
                              itemBuilder: (_, i) {
                                final conv = visible[i];
                                final isCurrent = conv.id == activeId;
                                final isDoc = conv.mode != 'assistant';
                                return InkWell(
                                  onTap: () {
                                    Navigator.of(sheetCtx).pop();
                                    _openConversation(conv, vi);
                                  },
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? AppColors.teal.withOpacity(0.09)
                                          : AppColors.canvas,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isCurrent
                                            ? AppColors.teal
                                            : AppColors.teal.withOpacity(0.2),
                                        width: isCurrent ? 1.4 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2.5),
                                              decoration: BoxDecoration(
                                                color: (isDoc
                                                        ? AppColors.teal
                                                        : AppColors.lavender)
                                                    .withOpacity(0.14),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    isDoc
                                                        ? Icons.smart_toy_outlined
                                                        : Icons
                                                            .question_answer_outlined,
                                                    size: 11.5,
                                                    color: isDoc
                                                        ? AppColors.teal
                                                        : AppColors.lavender,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    isDoc
                                                        ? (vi
                                                            ? 'Bác sĩ 3D'
                                                            : '3D Doctor')
                                                        : (vi
                                                            ? 'Trợ lý AI'
                                                            : 'Assistant'),
                                                    style: AppText.sans(
                                                      size: 10,
                                                      weight: FontWeight.w600,
                                                      color: isDoc
                                                          ? AppColors.teal
                                                          : AppColors.lavender,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              vi
                                                  ? '${conv.messages.length} tin nhắn'
                                                  : '${conv.messages.length} msgs',
                                              style: AppText.sans(
                                                size: 10.5,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                            if (isCurrent) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: AppColors.teal,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                ),
                                                child: Text(
                                                  vi ? 'Đang mở' : 'Active',
                                                  style: AppText.sans(
                                                    size: 9.5,
                                                    weight: FontWeight.w600,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            const Spacer(),
                                            Text(
                                              _formatConvTimestamp(
                                                  conv.updatedAt, vi),
                                              style: AppText.sans(
                                                size: 10.2,
                                                color: AppColors.muted,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            InkWell(
                                              onTap: () => app
                                                  .deleteChatConversation(
                                                      conv.id),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: const Padding(
                                                padding: EdgeInsets.all(4),
                                                child: Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 16,
                                                  color: AppColors.muted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          conv.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.sans(
                                            size: 13.5,
                                            weight: FontWeight.w600,
                                            color: AppColors.text,
                                          ),
                                        ),
                                        if (conv
                                            .lastMessagePreview.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            conv.lastMessagePreview,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppText.sans(
                                              size: 11.8,
                                              height: 1.4,
                                              color: AppColors.textSoft,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (mounted) setState(() => _modalOpen = false);
  }

  Widget _historyFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal : AppColors.canvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.teal
                : AppColors.teal.withOpacity(0.25),
          ),
        ),
        child: Text(
          label,
          style: AppText.sans(
            size: 11.2,
            weight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSoft,
          ),
        ),
      ),
    );
  }

  Future<void> _askChibi3d(bool vi, [String? preset]) async {
    final q = (preset ?? _chibiCtrl.text).trim();
    if (q.isEmpty || _chibiBusy) return;
    if (preset == null) _chibiCtrl.clear();

    _voice.unlockAudio();
    FocusScope.of(context).unfocus();
    final app = context.read<AppState>();
    final docName = app.doctorDisplayName(isVi: vi);
    final historySnapshot = List<Map<String, String>>.from(_doctorHistory);
    final memoryInsight = ConversationEmotionAnalyzer.mineMemory(
      conversations: app.chatConversations,
      todayCheckIns: app.todayCheckIns,
      vi: vi,
    );
    final persona = app.companionPersona;
    final personaProfile = persona.toPromptProfile(vi: vi);
    final preEmotion = ConversationEmotionAnalyzer.analyzeTurn(
      userText: q,
      recentHistory: historySnapshot,
    );

    _emotionResetTimer?.cancel();
    _cancelHandsFreeIdleTimer();
    setState(() {
      _chibiBusy = true;
      _chibiAlert = preEmotion == CompanionEmotion.alert;
      if (preEmotion != CompanionEmotion.neutral) {
        _chibiEmotion = preEmotion;
      }
      _voiceBanner = null;
      _doctorLastUserMsg = q;
    });

    try {
      RagAnswer res;
      if (_canReachRagBackend) {
        try {
          res = await _rag.ask(
            q,
            lang: vi ? 'vi' : 'en',
            doctorName: docName,
            concise: true,
            history: historySnapshot,
            memorySummary: memoryInsight.promptSummary,
            personaProfile: personaProfile,
          );
        } catch (_) {
          if (ApiConfig.cloudChatUrl.isEmpty) rethrow;
          res = await _rag.askCloudCompanion(
            ApiConfig.cloudChatUrl,
            q,
            lang: vi ? 'vi' : 'en',
            doctorName: docName,
            concise: true,
            history: historySnapshot,
            memorySummary: memoryInsight.promptSummary,
            personaProfile: personaProfile,
          );
        }
      } else if (ApiConfig.cloudChatUrl.isNotEmpty) {
        res = await _rag.askCloudCompanion(
          ApiConfig.cloudChatUrl,
          q,
          lang: vi ? 'vi' : 'en',
          doctorName: docName,
          concise: true,
          history: historySnapshot,
          memorySummary: memoryInsight.promptSummary,
          personaProfile: personaProfile,
        );
      } else {
        throw const RagException('offline_public_web');
      }
      if (!mounted) return;
      final rawSpoken = res.voiceSummary.isNotEmpty ? res.voiceSummary : res.answer;
      final stripped = ConversationEmotionAnalyzer.extractEmoteTag(rawSpoken);
      final spoken = stripped.text.isNotEmpty ? stripped.text : rawSpoken;
      final serverEmoteHint =
          stripped.emote.isNotEmpty ? stripped.emote : res.emote;
      final detectedEmotion = ConversationEmotionAnalyzer.analyzeTurn(
        userText: q,
        assistantReply: spoken,
        serverEmote: serverEmoteHint,
        recentHistory: historySnapshot,
      );
      final emote = detectedEmotion != CompanionEmotion.neutral
          ? detectedEmotion.wireKey
          : serverEmoteHint;

      _recordDoctorTurn(q, spoken);
      unawaited(app.learnFromCompanionTurn(userText: q, emotion: detectedEmotion));
      unawaited(
        _saveTurnToHistory(
          isDoctorMode: true,
          doctorName: docName,
          vi: vi,
          userText: q,
          assistantText: spoken,
          emote: emote,
          modelMode: res.mode,
        ),
      );
      setState(() {
        _backendOnline = true;
        _doctorLastReply = spoken;
      });
      _setCompanionEmotion(
        res.status == 'safety_redirect'
            ? CompanionEmotion.alert
            : detectedEmotion,
        hold: const Duration(seconds: 7),
      );
      if (_autoSpeak && spoken.isNotEmpty) {
        _toggleSpeak(
          'doctor_voice',
          spoken,
          vi,
          onDone: () {
            if (mounted) {
              setState(() => _doctorChatUnlocked = true);
              _resumeHandsFreeAfterReply(vi);
            }
          },
        );
      } else {
        setState(() => _doctorChatUnlocked = true);
        _resumeHandsFreeAfterReply(vi);
      }
    } catch (_) {
      if (!mounted) return;
      final local = _localDoctorFallback(
        q,
        vi: vi,
        docName: docName,
        history: historySnapshot,
        memory: memoryInsight,
        persona: persona,
      );
      final detectedEmotion = ConversationEmotionAnalyzer.analyzeTurn(
        userText: q,
        assistantReply: local.answer,
        serverEmote: local.emote,
        recentHistory: historySnapshot,
      );
      _recordDoctorTurn(q, local.answer);
      unawaited(app.learnFromCompanionTurn(userText: q, emotion: detectedEmotion));
      unawaited(
        _saveTurnToHistory(
          isDoctorMode: true,
          doctorName: docName,
          vi: vi,
          userText: q,
          assistantText: local.answer,
          emote: detectedEmotion != CompanionEmotion.neutral
              ? detectedEmotion.wireKey
              : local.emote,
          modelMode: local.mode,
        ),
      );
      setState(() {
        _backendOnline = false;
        _doctorLastReply = local.answer;
      });
      _setCompanionEmotion(
        detectedEmotion,
        hold: const Duration(seconds: 7),
      );
      if (_autoSpeak && local.answer.isNotEmpty) {
        _toggleSpeak(
          'doctor_voice',
          local.answer,
          vi,
          onDone: () {
            if (mounted) {
              setState(() => _doctorChatUnlocked = true);
              _resumeHandsFreeAfterReply(vi);
            }
          },
        );
      } else {
        setState(() => _doctorChatUnlocked = true);
        _resumeHandsFreeAfterReply(vi);
      }
    } finally {
      if (mounted) setState(() => _chibiBusy = false);
    }
  }

  RagAnswer _localDoctorFallback(
    String q, {
    required bool vi,
    required String docName,
    List<Map<String, String>> history = const [],
    ConversationMemoryInsight? memory,
    CompanionPersona? persona,
  }) {
    final low = q.toLowerCase();
    final pick = _offlineTurn++;
    String ans;
    String emote = 'speak';
    final inferred = ConversationEmotionAnalyzer.analyzeTurn(
      userText: q,
      recentHistory: history,
    );
    final playful = (persona?.playfulness ?? 0.45) >= 0.58;
    final recallHintVi = (memory != null && memory.recurringTopics.isNotEmpty)
        ? ' Mình vẫn nhớ mấy hôm nay bạn bận tâm chuyện ${memory.recurringTopics.first} đấy.'
        : '';
    final recallHintEn = (memory != null && memory.recurringTopics.isNotEmpty)
        ? ' I remember you brought up ${memory.recurringTopics.first} earlier too.'
        : '';

    if (RegExp(r'(đau ngực|khó thở|ngất|co giật|liệt mặt|yếu nửa người|nói ngọng|cấp cứu|chest pain|shortness of breath|faint|seizure|stroke|emergency)')
        .hasMatch(low)) {
      emote = 'alert';
      ans = vi
          ? 'Dấu hiệu này không nên chủ quan đâu bạn ơi, bạn ghé cơ sở y tế gần nhất kiểm tra ngay cho yên tâm nhé.'
          : 'Please do not brush that off—get checked at the nearest clinic right away so you stay safe.';
    } else if (inferred == CompanionEmotion.frustrated) {
      emote = 'frustrated';
      ans = vi
          ? 'Trời ơi nghe bạn làm việc ngập đầu mà mình cũng bực thay luôn á!$recallHintVi Tạm rời màn hình 5 phút thả lỏng vai gáy đi nha, công việc còn đó chứ sức khỏe là của bạn đó!'
          : 'No wonder you feel frustrated carrying all that workload!$recallHintEn Please step away from your desk for five minutes to unwind your shoulders—your well-being comes first!';
    } else if (inferred == CompanionEmotion.worried) {
      emote = 'worried';
      ans = vi
          ? 'Nghe bạn nói mà mình cũng lo theo nè, hít vào thật sâu thở ra thật chậm cùng mình một nhịp nha.$recallHintVi Điều gì làm bạn bồn chồn nhất lúc này, kể mình nghe đi?'
          : 'I hear how worried you sound—let us take one slow, steady breath together right now.$recallHintEn What is weighing on your mind the most?';
    } else if (inferred == CompanionEmotion.cry || inferred == CompanionEmotion.sad) {
      emote = inferred.wireKey;
      ans = vi
          ? 'Nghe bạn kể mà mình cũng rưng rưng thương bạn ghê. Cứ khóc một chút cho nhẹ lòng rồi kể mình nghe chuyện gì làm bạn buồn thế?$recallHintVi'
          : 'Hearing how heavy that feels honestly tears me up too. Let it out if you need to—what hurt you the most today?$recallHintEn';
    } else if (inferred == CompanionEmotion.dance || inferred == CompanionEmotion.joy) {
      emote = 'dance';
      ans = vi
          ? (playful
              ? 'Ối xời đỉnh quá bạn ơi, nghe mà mình muốn nhảy tưng lên ăn mừng cùng luôn nè!$recallHintVi Tối nay định tự thưởng gì chưa?'
              : 'Nghe tin vui của bạn mà mình mừng lây luôn đấy!$recallHintVi Kể mình nghe cảm giác lúc đó đi!')
          : (playful
              ? 'Yes!! That is huge, I am practically jumping over here with you!$recallHintEn How are you celebrating?'
              : 'That makes me so happy to hear!$recallHintEn Tell me how it happened!');
    } else if (inferred == CompanionEmotion.surprise) {
      emote = 'surprise';
      ans = vi
          ? 'Ủa thật luôn hả?! Bất ngờ xỉu luôn á, kể đầu đuôi mình nghe với!'
          : 'Wait, seriously?! No way—tell me what happened from the top!';
    } else if (RegExp(r'(mỏi gối|đau gối|khớp gối|đầu gối|tê tay|tê chân|tê bì|tê ngón|kiến bò|chuột rút|đau khớp|mỏi khớp|đau lưng|mỏi lưng|vai gáy|mỏi cổ|đau cổ|cổ tay|knee|joint|numb|tingling|pins and needles|cramp|back pain|neck pain|shoulder pain)')
        .hasMatch(low)) {
      emote = 'check';
      final hasKneeOrJoint = RegExp(r'(gối|khớp|lưng|vai|cổ|knee|joint|back|neck|shoulder)').hasMatch(low);
      final hasNumb = RegExp(r'(tê|kiến bò|chuột rút|numb|tingling|cramp)').hasMatch(low);
      if (hasKneeOrJoint && hasNumb) {
        ans = vi
            ? 'Nghe bạn bảo mỏi khớp kèm tê bì là thấy khó chịu lắm rồi nè. Tình trạng này thường gặp nhất khi mình ngồi hoặc đứng giữ một tư thế quá lâu, chèn ép nhẹ dây thần kinh hoặc tuần hoàn kém, đôi khi do thiếu nước điện giải hay vitamin nhóm B. Bạn thử đứng dậy đi lại nhẹ, xoay giãn cổ tay và khớp gối, chườm ấm rồi kể mình nghe bạn bị mấy hôm rồi và có hay ngồi máy lâu không nhé?'
            : 'Knee or joint fatigue paired with hand numbness sounds really uncomfortable. Most often this comes from holding one posture too long, mild nerve or circulation compression, or low hydration and B vitamins. Try standing up to gently stretch your knees and wrists with a warm compress—how long has this been going on, and have you been sitting or typing a lot lately?';
      } else if (hasNumb) {
        ans = vi
            ? 'Cảm giác tê tay chân kiểu châm chích khá khó chịu nhỉ, mình hiểu mà. Thường gặp nhất là do đè ép dây thần kinh khi tì tay, gõ máy nhiều, ngồi khoanh chân lâu hoặc thiếu máu nuôi tạm thời. Bạn thả lỏng, lắc nhẹ tay chân và xoay khớp vài phút cho máu lưu thông; nếu tê kéo dài nhiều ngày hoặc thấy cầm nắm yếu dần thì nhớ đi khám chuyên khoa thần kinh cho yên tâm nha.'
            : 'Hand or foot numbness and tingling can feel really unsettling. Usually it happens from mild nerve compression while typing, leaning on your wrist, or sitting in one position too long. Shake out and gently stretch your hands and feet to boost circulation, and check in with a doctor if the numbness lingers for days or comes with weakness.';
      } else {
        ans = vi
            ? 'Mỏi gối hay đau mỏi lưng, cổ vai gáy là chuyện rất nhiều người gặp khi vận động mạnh, đứng lâu hoặc ngồi sai tư thế. Bạn thử chườm ấm chỗ mỏi khoảng 15 phút, duỗi giãn nhẹ nhàng và hạn chế ngồi xổm hay mang vác nặng hôm nay nhé. Hôm qua bạn có đi bộ nhiều hay ngồi làm việc liên tục không?'
            : 'Knee, back, or neck-and-shoulder aching is very common after long sitting, posture strain, or extra movement. Try a warm compress for 15 minutes, gentle stretching, and taking it easy on heavy loads today. Have you been on your feet or at a desk longer than usual?';
      }
    } else if (RegExp(r'^(xin chào|chào|alo|hello|hi|hey)\b').hasMatch(low) &&
        low.length <= 42) {
      emote = 'wave';
      final opts = vi
          ? [
              'Chào bạn nha! Mình là $docName, bạn đồng hành của bạn đây. Hôm nay cơ thể và tinh thần bạn thế nào, kể mình nghe với?',
              'Mình đây rồi! Hôm nay của bạn trôi qua ổn không, trong người có chỗ nào khó chịu hay muốn tâm sự gì với mình không nè?',
            ]
          : [
              'Hey there! I am $docName, right here beside you. How are your body and mood feeling today?',
              'Hi my friend! How has your day been going—anything bothering you or anything you want to chat about?',
            ];
      ans = opts[pick % opts.length];
    } else if (RegExp(r'(cảm ơn|cám ơn|thank|nhảy|dance|dễ thương|giỏi|vui quá|tuyệt vời)')
        .hasMatch(low)) {
      emote = inferred == CompanionEmotion.love ? 'love' : 'dance';
      ans = vi
          ? 'Không có chi đâu bạn đồng hành ơi! Lúc nào mệt hay cần ai lắng nghe cứ gọi mình nhé, nhớ uống đủ nước và thương bản thân mình nha!'
          : 'Anytime, my friend! Whenever you feel tired or just want someone in your corner, I am right here—stay hydrated and take good care of yourself!';
    } else if (RegExp(r'(chạy bộ|tập gym|tập thể dục|mỏi cơ|đau cơ|bắp chân|căng cơ|workout|gym|running|sore)')
        .hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Mỏi cơ sau lúc tập là dấu hiệu cơ bắp đang thích nghi và khỏe lên đấy, bạn đừng quá lo nhé. Bạn giãn cơ thật chậm, uống đủ nước kèm chút điện giải và ngủ sâu đêm nay cho cơ hồi phục; nếu vùng nào căng tức nhiều thì chườm mát 15 phút là dịu ngay.'
          : 'Post-workout muscle soreness is a normal sign your body is adapting and getting stronger. Try slow stretching, water with electrolytes, and good sleep tonight; a 15-minute cool compress helps if one spot feels extra tender.';
    } else if (RegExp(r'(ăn gì|món gì|uống gì|dinh dưỡng|đói|bữa tối|bữa sáng|cà phê|trà|nước|eat|food|meal|coffee|water|diet)')
        .hasMatch(low)) {
      emote = 'speak';
      ans = vi
          ? 'Để giữ sức bền cả ngày mà không bị nặng bụng, bạn ưu tiên bữa ăn có đạm lành như trứng, cá, thịt gà cùng rau xanh và chút tinh bột vừa phải nhé. Nhớ nhấp từng ngụm nước lọc ấm đều trong ngày và bớt cà phê sau 3 giờ chiều để tối ngủ ngon hơn nha!'
          : 'For steady energy without feeling sluggish, try a balanced meal with lean protein like eggs, fish, or chicken, plenty of greens, and moderate whole carbs. Sip water steadily and go easy on caffeine after mid-afternoon so you sleep well tonight!';
    } else if (RegExp(r'(mắt|khô mắt|mỏi mắt|nhìn mờ|màn hình|eye|dry eyes|screen)')
        .hasMatch(low)) {
      emote = 'care';
      ans = vi
          ? 'Nhìn màn hình lâu dễ làm mắt khô rát và mỏi lắm đó bạn ơi. Bây giờ bạn thử rời mắt nhìn ra xa khoảng 20 giây, chớp mắt chậm vài nhịp rồi nhỏ thêm nước mắt nhân tạo nếu có sẵn nhé. Tối nay nhớ cho mắt nghỉ sớm hơn một chút nha!'
          : 'Staring at screens for hours really dries out and strains your eyes. Look away into the distance for 20 seconds right now, blink slowly a few times, and use gentle lubricating drops if you have them.';
    } else if (RegExp(r'(đau bụng|dạ dày|ợ chua|đầy hơi|đầy bụng|buồn nôn|tiêu chảy|táo bón|tiêu hóa|ăn không tiêu|stomach|nausea|reflux|bloat|diarrhea|constipation)')
        .hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Bụng dạ khó chịu chắc khiến bạn mệt và ăn không ngon rồi. Thường hay do ăn thất thường, đồ nhiều dầu cay hoặc lúc căng thẳng dạ dày co bóp mạnh hơn; bạn thử uống từng ngụm nước ấm, ăn món nhẹ dễ tiêu như cháo hay súp và đừng nằm ngay sau ăn nhé. Bạn đang đau vùng trên rốn hay kèm buồn nôn không?'
          : 'An upset stomach can drain your energy fast. It is often triggered by irregular meals, rich or spicy food, or stress—try small sips of warm water, light bland food, and staying upright after eating. Are you feeling pain higher up or any nausea?';
    } else if (RegExp(r'(đau đầu|nhức đầu|chóng mặt|choáng|hoa mắt|headache|migraine|dizzy|lightheaded)')
        .hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Nghe bạn bị đau đầu hay choáng là thấy hơi oải rồi nè. Đa số các cơn đau đầu nhẹ hằng ngày hay bắt nguồn từ thiếu ngủ, uống ít nước, bỏ bữa hoặc căng thẳng kéo dài. Bạn tạm nghỉ mắt vài phút, uống một ly nước ấm và thả lỏng cổ vai nhé; hôm nay bạn có ngủ ít hay bỏ bữa nào không?'
          : 'Dealing with a headache or dizziness is never fun. Everyday headaches most often come from dehydration, poor sleep, skipped meals, or tension. Take a quiet pause, drink a full glass of water, and relax your shoulders—have you had enough water and sleep today?';
    } else if (RegExp(r'(mệt mỏi|mệt quá|uể oải|kiệt sức|oải|buồn ngủ|thiếu năng lượng|fatigue|tired|exhausted|drained)')
        .hasMatch(low)) {
      emote = 'care';
      ans = vi
          ? 'Nghe giọng là biết bạn đang hơi đuối rồi, vất vả cho bạn quá. Những lúc uể oải thế này thường do cơ thể đang thiếu giấc ngủ sâu, thiếu nước hoặc quá tải áp lực; bạn cho mình nghỉ ngắn 10 phút, uống cốc nước mát và hít thở chậm vài nhịp nhé. Mấy hôm nay bạn có phải thức khuya nhiều không?'
          : 'It sounds like your battery is running really low—you have been working hard. That heavy tiredness often comes from sleep debt, dehydration, or nonstop stress. Give yourself a real 10-minute breather with a glass of water—have you been staying up late lately?';
    } else if (RegExp(r'(ho|sốt|đau họng|rát họng|cảm|sổ mũi|nghẹt mũi|ớn lạnh|cough|fever|cold|sore throat|runny nose)')
        .hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Trời hay đổi gió nên bị ho, rát họng hay sốt nhẹ dễ mệt người lắm nè. Bạn uống thật nhiều nước ấm, súc họng bằng nước muối loãng, giữ ấm cổ và nghỉ ngơi sớm để cơ thể tự chống lại siêu vi nhẹ nha; nhớ theo dõi nhiệt độ và đi khám nếu sốt trên 38,5 độ kéo dài quá 3 ngày nhé.'
          : 'A cough, sore throat, or low fever can really knock you down. Drink plenty of warm fluids, gargle warm salt water, keep warm, and let your body rest; check with a doctor if high fever lasts more than 3 days.';
    } else if (RegExp(r'(ngứa|nổi mẩn|dị ứng|phát ban|mề đay|mụn|rash|itch|allergy|hives)')
        .hasMatch(low)) {
      emote = 'check';
      ans = vi
          ? 'Bị ngứa hay nổi mẩn khó chịu lắm nhỉ, bạn cố gắng đừng gãi mạnh kẻo trầy da nha. Thường hay do dị ứng thời tiết, thức ăn mới hoặc tiếp xúc xà phòng, bụi phấn; bạn có thể rửa nhẹ bằng nước mát và mặc đồ thoáng. Mẩn có lan nhanh hay kèm khó thở không bạn?'
          : 'Itching or a sudden rash can be super irritating—try not to scratch so the skin stays calm. It is often linked to a new food, weather change, or detergent. Rinse gently with cool water and keep an eye out for rapid spreading or breathing trouble.';
    } else if (RegExp(r'(căng thẳng|stress|lo lắng|mất ngủ|khó ngủ|ngủ|buồn|cô đơn|áp lực|chán|nản|sleep|anxious|stressed|insomnia|sad|lonely)')
        .hasMatch(low)) {
      emote = 'care';
      ans = vi
          ? 'Mình ở đây nghe bạn nè, có chuyện gì khiến bạn nặng lòng hay khó ngủ cứ trút bớt với mình nha. Ngay lúc này bạn thử hít chậm vào 4 giây, giữ nhẹ rồi thở dài ra 6 giây cùng mình vài nhịp để dịu nhịp tim xuống trước nhé.'
          : 'I am right here with you—you do not have to carry everything alone. Let us take a slow breath together right now: inhale gently for 4 seconds and exhale softly for 6 seconds, then tell me what has been weighing on you.';
    } else if (RegExp(r'(huyết áp|tim đập nhanh|blood pressure|hypertension|heart rate)').hasMatch(low)) {
      ans = vi
          ? 'Ngưỡng tăng huyết áp thường được tính từ 140/90 mmHg trở lên khi đo đúng cách ở hai ngày khác nhau. Trước khi đo bạn nhớ ngồi tựa lưng nghỉ yên 5 phút, thả lỏng tay ngang tim và ăn nhạt bớt muối hằng ngày cho tim mạch khỏe lâu dài nha.'
          : 'Hypertension is generally defined as blood pressure at or above 140/90 mmHg measured properly on two different days. Rest quietly for 5 minutes before checking and keep daily sodium modest to support your heart.';
    } else {
      emote = 'check';
      final opts = vi
          ? [
              'Mình nghe bạn kể về "$q" rồi nè. Để mình đồng hành và góp ý sát nhất cho bạn, tình trạng này xuất hiện từ lúc nào và chỗ nào khiến bạn khó chịu nhất?',
              'Cảm ơn bạn đã chia sẻ với mình về "$q" nha. Bạn kể thêm chút nữa được không—hiện tại bạn có thấy kèm theo cảm giác nào khác hay thay đổi sinh hoạt mấy hôm nay không?',
            ]
          : [
              'I hear you on "$q", my friend. To help in the most relevant way, when did this start and what part is bothering you the most right now?',
              'Thanks for opening up about "$q". Tell me a little more—have you noticed any other changes in how you feel or your routine over the past couple of days?',
            ];
      ans = opts[pick % opts.length];
    }

    return RagAnswer(
      status: emote == 'alert' ? 'safety_redirect' : 'answered',
      lang: vi ? 'vi' : 'en',
      answer: ans,
      voiceSummary: ans,
      emote: emote,
      sources: const [],
      safetyNotice: vi
          ? 'Mình đồng hành chia sẻ thông tin tham khảo sức khỏe, không thay thế chẩn đoán trực tiếp của bác sĩ.'
          : 'Friendly health reference companion; not a substitute for an in-person medical diagnosis.',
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
    final isDigest = RegExp(r'(heartburn|ợ|bụng|dạ dày|tiêu hóa|nôn|stomach|nausea)').hasMatch(text);
    final isMusculoNerve = RegExp(r'(gối|tê|khớp|lưng|vai|cổ|chuột rút|cơ|knee|numb|tingling|joint|back|neck|muscle)').hasMatch(text);

    final top = isMusculoNerve
        ? ConditionAssessment(
            id: 'musculo_posture_nerve',
            name: vi
                ? 'Căng mỏi cơ khớp / Chèn ép thần kinh nhẹ do tư thế'
                : 'Musculoskeletal Strain / Mild Posture-Related Nerve Compression',
            baseRate: vi ? 'Rất phổ biến' : 'Very common',
            likelihoodBand: 'high',
            likelihoodLabel: vi
                ? 'Phù hợp cao · Nguyên nhân thường gặp'
                : 'Strong match · Common primary-care cause',
            matchedSymptoms: symptomIds.isNotEmpty
                ? symptomIds
                : [vi ? 'Mỏi khớp / Tê bì tay chân' : 'Joint fatigue / Limb numbness'],
            summary: vi
                ? 'Thường gặp khi ngồi hoặc đứng lâu một tư thế, làm việc máy tính nhiều, vận động quá sức, tuần hoàn ngoại biên kém hoặc thiếu nước điện giải và vitamin nhóm B.'
                : 'Commonly linked to prolonged sitting or standing, repetitive desk posture, muscle/joint overload, reduced peripheral circulation, or low hydration and B vitamins.',
            selfCare: vi
                ? 'Thay đổi tư thế mỗi 45 phút, giãn cơ nhẹ cổ tay và khớp gối, chườm ấm 15 phút và bổ sung đủ nước cùng thực phẩm giàu vitamin B.'
                : 'Change posture every 45 minutes, gently stretch joints and wrists, apply a 15-minute warm compress, and stay well hydrated.',
            whenToSeeDoctor: vi
                ? 'Đi khám nếu tê bì kéo dài trên 1 tuần, yếu cơ cầm nắm, sưng nóng đỏ khớp hoặc tê lan nhanh một bên người.'
                : 'See a doctor if numbness lasts over a week, causes grip weakness, joint swelling, or rapidly spreads on one side.',
          )
        : isResp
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
                        ? 'Mệt mỏi / Căng thẳng sinh hoạt & thiếu ngủ'
                        : 'Everyday Fatigue / Sleep & Stress Tension',
                    baseRate: vi ? 'Rất phổ biến' : 'Very common',
                    likelihoodBand: 'high',
                    likelihoodLabel: vi
                        ? 'Phù hợp cao · Nguyên nhân thường gặp'
                        : 'Strong match · Common primary-care cause',
                    matchedSymptoms: symptomIds.isNotEmpty
                        ? symptomIds
                        : [freeText.isNotEmpty ? freeText : (vi ? 'Mệt mỏi hằng ngày' : 'Everyday discomfort')],
                    summary: vi
                        ? 'Các biểu hiện nhẹ hằng ngày thường liên quan đến thiếu ngủ, mất nước, áp lực tinh thần hoặc sinh hoạt thất thường.'
                        : 'Mild everyday symptoms are commonly tied to poor sleep, dehydration, stress, or irregular routines.',
                    selfCare: vi
                        ? 'Ngủ đủ giấc, nghỉ mắt định kỳ, uống đủ nước và giãn cơ nhẹ nhàng.'
                        : 'Prioritise sleep, take breaks, hydrate well, and stretch gently.',
                    whenToSeeDoctor: vi
                        ? 'Đi khám nếu triệu chứng nặng dần, kéo dài trên 1–2 tuần hoặc kèm dấu hiệu bất thường.'
                        : 'See a doctor if symptoms worsen, last over 1–2 weeks, or come with red flags.',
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
      if (!_canReachRagBackend) {
        throw const RagException('offline_public_web');
      }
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

    _voice.unlockAudio();
    FocusScope.of(context).unfocus();
    final docName = context.read<AppState>().doctorDisplayName(isVi: vi);
    final historySnapshot = <Map<String, String>>[];
    for (final ex in _exchanges) {
      if (ex.question.trim().isNotEmpty) {
        historySnapshot.add({'role': 'user', 'content': ex.question.trim()});
      }
      final prevAns = ex.response?.answer.trim() ?? '';
      if (prevAns.isNotEmpty) {
        historySnapshot.add({'role': 'assistant', 'content': prevAns});
      }
    }
    if (historySnapshot.length > 12) {
      historySnapshot.removeRange(0, historySnapshot.length - 12);
    }
    setState(() {
      _sendingQa = true;
      _voiceBanner = null;
      _exchanges.add(_ChatExchange(question: q, loading: true));
    });
    _scrollToBottom();

    try {
      RagAnswer res;
      if (_canReachRagBackend) {
        try {
          res = await _rag.ask(
            q,
            lang: vi ? 'vi' : 'en',
            doctorName: docName,
            history: historySnapshot,
          );
        } catch (_) {
          if (ApiConfig.cloudChatUrl.isEmpty) rethrow;
          res = await _rag.askCloudCompanion(
            ApiConfig.cloudChatUrl,
            q,
            lang: vi ? 'vi' : 'en',
            doctorName: docName,
            concise: false,
            history: historySnapshot,
          );
        }
      } else if (ApiConfig.cloudChatUrl.isNotEmpty) {
        res = await _rag.askCloudCompanion(
          ApiConfig.cloudChatUrl,
          q,
          lang: vi ? 'vi' : 'en',
          doctorName: docName,
          concise: false,
          history: historySnapshot,
        );
      } else {
        throw const RagException('offline_public_web');
      }
      if (!mounted) return;
      final idx = _exchanges.length - 1;
      setState(() {
        _backendOnline = true;
        _exchanges[idx] = _ChatExchange(question: q, response: res);
      });
      unawaited(
        _saveTurnToHistory(
          isDoctorMode: false,
          doctorName: docName,
          vi: vi,
          userText: q,
          assistantText: res.answer,
          emote: res.emote,
          modelMode: res.mode,
        ),
      );
      if (_autoSpeak && res.answer.isNotEmpty) {
        final spoken =
            res.voiceSummary.isNotEmpty ? res.voiceSummary : res.answer;
        _toggleSpeak(
          'qa_$idx',
          spoken,
          vi,
          onDone: () => _resumeHandsFreeAfterReply(vi),
        );
      } else {
        _resumeHandsFreeAfterReply(vi);
      }
    } catch (_) {
      if (!mounted) return;
      final local = _localDoctorFallback(q, vi: vi, docName: docName);
      final idx = _exchanges.length - 1;
      setState(() {
        _backendOnline = false;
        _exchanges[idx] = _ChatExchange(question: q, response: local);
      });
      unawaited(
        _saveTurnToHistory(
          isDoctorMode: false,
          doctorName: docName,
          vi: vi,
          userText: q,
          assistantText: local.answer,
          emote: local.emote,
          modelMode: local.mode,
        ),
      );
      if (_autoSpeak && local.answer.isNotEmpty) {
        _toggleSpeak(
          'qa_$idx',
          local.answer,
          vi,
          onDone: () => _resumeHandsFreeAfterReply(vi),
        );
      } else {
        _resumeHandsFreeAfterReply(vi);
      }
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
    if (app.isGuest || !app.isAuthenticated) {
      return _buildGuestLockedView(context, vi);
    }
    final desiredLang = vi ? 'vi' : 'en';
    final doctorName = app.doctorDisplayName(isVi: vi);

    if (_activeLangCode.isNotEmpty && _activeLangCode != desiredLang) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _voice.stopSpeaking();
        _voice.stopListening(submit: false);
        setState(() {
          _activeLangCode = desiredLang;
          _activeDoctorConversationId = null;
          _activeAssistantConversationId = null;
          _doctorLastUserMsg = '';
          _doctorLastReply = '';
          _doctorHistory.clear();
          _exchanges.clear();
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

  Widget _buildGuestLockedView(BuildContext context, bool vi) {
    return PaperBackground(
      tint: const Color(0xFFEAF3EC),
      blob: AppColors.tealSoft,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: PaperCard(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.teal, Color(0xFF4F8E65)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.teal.withOpacity(0.28),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      vi
                          ? 'Trợ lý AI chỉ dành cho thành viên'
                          : 'AI Health Companion is for members',
                      textAlign: TextAlign.center,
                      style: AppText.serif(
                        size: 21,
                        weight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      vi
                          ? 'Chế độ Khách (Guest) không được sử dụng Trợ lý Sức khỏe AI và Bác sĩ 3D. Vui lòng đăng nhập hoặc tạo tài khoản để trò chuyện giọng nói, đánh giá triệu chứng và lưu lịch sử hội thoại.'
                          : 'Guest Mode cannot access the AI Health Companion or 3D Doctor. Please sign in or create an account to unlock voice chat, symptom assessment, and saved history.',
                      textAlign: TextAlign.center,
                      style: AppText.sans(
                        size: 13.5,
                        height: 1.55,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => context.read<AppState>().logout(),
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: Text(
                          vi
                              ? 'Đăng nhập / Tạo tài khoản'
                              : 'Sign In / Create Account',
                          style: AppText.sans(
                            size: 14,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool vi, String doctorName) {
    final micOk = _voice.micConnected;
    final compact = MediaQuery.sizeOf(context).width < 390;
    final convCount = context.watch<AppState>().chatConversations.length;

    final app = context.watch<AppState>();
    final activeConv = app.findChatConversation(_activeDoctorConversationId);
    final totalConvs = app.chatConversations.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 8, compact ? 10 : 14, 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: compact ? 34 : 38,
            height: compact ? 34 : 38,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.teal.withOpacity(0.32)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset('assets/chibi_doctor.png', fit: BoxFit.contain),
            ),
          ),
          SizedBox(width: compact ? 7 : 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vi ? 'Trợ lý Sức khỏe' : 'Health Assistant',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.serif(
                      size: compact ? 16.5 : 18.5, weight: FontWeight.w600),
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
                            size: compact ? 10.5 : 11,
                            weight: FontWeight.w600,
                            color: AppColors.teal,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.edit_rounded,
                          size: 11.5, color: AppColors.teal),
                      if (!compact) ...[
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            vi ? 'Đổi tên' : 'Rename',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.sans(
                              size: 10,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_voice.isSpeaking) _voice.stopSpeaking();
                      final next = !_autoSpeak;
                      setState(() => _autoSpeak = next);
                      context.read<AppState>().setAutoSpeakEnabled(next);
                    },
                    child: Container(
                      padding: EdgeInsets.all(compact ? 5 : 5.5),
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
                        size: compact ? 13 : 14,
                        color: _autoSpeak ? AppColors.teal : AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => _showConversationHistorySheet(vi),
                    child: Container(
                      margin: const EdgeInsets.only(right: 5),
                      padding: EdgeInsets.symmetric(
                          horizontal: compact ? 6 : 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.teal.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.teal.withOpacity(0.32),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.history_rounded,
                            size: 11,
                            color: AppColors.teal,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            convCount > 0
                                ? (vi ? 'Lịch sử ($convCount)' : 'History ($convCount)')
                                : (vi ? 'Lịch sử' : 'History'),
                            style: AppText.sans(
                              size: 9.5,
                              weight: FontWeight.w600,
                              color: AppColors.teal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _ensureMicPermissionWithDialog(vi),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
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
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitch(bool vi) {
    final compact = MediaQuery.sizeOf(context).width < 390;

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
            padding: EdgeInsets.symmetric(
                vertical: compact ? 6.5 : 7.5, horizontal: compact ? 3 : 4),
            decoration: BoxDecoration(
              color: active ? AppColors.teal : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: compact ? 13 : 14,
                      color: active ? Colors.white : AppColors.textSoft),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    maxLines: 1,
                    style: AppText.sans(
                      size: compact ? 10.2 : 11,
                      weight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? Colors.white : AppColors.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final app = context.watch<AppState>();
    final activeConv = app.findChatConversation(_activeDoctorConversationId);
    final totalConvs = app.chatConversations.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 2, compact ? 10 : 14, 6),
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
                          : _micHandsFree
                              ? (vi
                                  ? 'Mic rảnh tay đang nghe... Nói liên tục không cần bấm lại (tắt sau 15s im lặng).'
                                  : 'Hands-free mic listening... Auto-turns off after 15s of silence.')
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
    final screenSize = MediaQuery.sizeOf(context);
    final compact = screenSize.width < 390 || screenSize.height < 700;

    return LayoutBuilder(
      builder: (context, outer) {
        if (outer.maxWidth >= 680) {
          return _buildDesktopChibiStudio(
            vi: vi,
            doctorName: doctorName,
            outer: outer,
            showChatBox: showChatBox,
            isTalkingOrBusy: isTalkingOrBusy,
          );
        }

        final app = context.watch<AppState>();
    final activeConv = app.findChatConversation(_activeDoctorConversationId);
    final totalConvs = app.chatConversations.length;

    return Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 10 : 14,
            0,
            compact ? 10 : 14,
            compact ? 8 : 12,
          ),
          child: Column(
            children: [
              // Hero 3D Doctor stage — never overflows even when mobile keyboard is open!
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final availH = constraints.maxHeight;
                    if (availH < 64) {
                      return Center(
                        child: Text(
                          doctorName,
                          style: AppText.sans(
                            size: 12,
                            weight: FontWeight.w600,
                            color: AppColors.teal,
                          ),
                        ),
                      );
                    }
                    final stageHeight = availH.clamp(64.0, 480.0);
                    return Align(
                      alignment: Alignment.center,
                      child: Container(
                        height: stageHeight,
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
                          emotion: _chibiEmotion.wireKey,
                          lang: vi ? 'vi' : 'en',
                          doctorName: doctorName,
                          interactive: !_modalOpen,
                          emote: _chibiEmote,
                          emoteSeq: _chibiEmoteSeq,
                          height: stageHeight,
                          onTap: () => _onChibiEmote('wave', vi),
                          onEmote: (e) => _onChibiEmote(e, vi),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(height: compact ? 7 : 10),

              // Compact live voice caption (shows what user just said + natural AI doctor reply)
              if (_doctorLastReply.isNotEmpty || _doctorLastUserMsg.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                      horizontal: compact ? 10 : 12, vertical: compact ? 7 : 9),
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
                            if (_doctorHistory.isNotEmpty) ...[
                              Row(
                                children: [
                                  Icon(Icons.forum_outlined,
                                      size: 11, color: AppColors.teal),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      vi
                                          ? 'Cuộc trò chuyện (${(_doctorHistory.length / 2).ceil()} lượt)'
                                          : 'Conversation (${(_doctorHistory.length / 2).ceil()} turns)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.sans(
                                        size: 10,
                                        weight: FontWeight.w600,
                                        color: AppColors.teal,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () =>
                                        _showConversationHistorySheet(vi),
                                    child: Text(
                                      vi ? 'Lịch sử' : 'History',
                                      style: AppText.sans(
                                        size: 10,
                                        weight: FontWeight.w600,
                                        color: AppColors.teal,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () =>
                                        _startNewConversation(_AiMode.chibi3d),
                                    child: Text(
                                      vi ? '+ Mới' : '+ New',
                                      style: AppText.sans(
                                        size: 10,
                                        weight: FontWeight.w600,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                            ],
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
                              constraints: BoxConstraints(
                                  maxHeight: compact ? 64 : 92),
                              child: SingleChildScrollView(
                                child: Text(
                                  _chibiBusy && _doctorLastReply.isEmpty
                                      ? (vi
                                          ? '$doctorName đang suy nghĩ...'
                                          : '$doctorName is thinking...')
                                      : _doctorLastReply,
                                  style: AppText.sans(
                                    size: compact ? 11.8 : 12.2,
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
                    : _buildVoiceFocusControls(vi, doctorName),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVoiceFocusControls(bool vi, String doctorName) {
    return Column(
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
                          setState(() => _doctorChatUnlocked = true);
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
                  backgroundColor: _voice.isSpeaking || _voice.isListening
                      ? AppColors.pink
                      : AppColors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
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
                    border: Border.all(color: AppColors.teal.withOpacity(0.28)),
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
      ],
    );
  }

  Widget _buildDesktopChibiStudio({
    required bool vi,
    required String doctorName,
    required BoxConstraints outer,
    required bool showChatBox,
    required bool isTalkingOrBusy,
  }) {
    final stageH = (outer.maxHeight - 16).clamp(320.0, 620.0);
    final quickStarters = vi
        ? [
            'Mỏi cổ vai gáy nên làm gì?',
            'Mình hay khó ngủ ban đêm',
            'Tư vấn bữa ăn nhẹ tốt cho sức khỏe',
          ]
        : [
            'What helps a stiff neck and shoulders?',
            'I am having trouble sleeping lately',
            'Suggest a light balanced meal today',
          ];

    final app = context.watch<AppState>();
    final activeConv = app.findChatConversation(_activeDoctorConversationId);
    final totalConvs = app.chatConversations.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left: Sleek portrait-proportioned 3D Doctor Studio stage
          Expanded(
            flex: 5,
            child: Container(
              height: stageH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4A6B53).withOpacity(0.13),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Chibi3dView(
                mood: _currentChibiMood,
                emotion: _chibiEmotion.wireKey,
                lang: vi ? 'vi' : 'en',
                doctorName: doctorName,
                interactive: !_modalOpen,
                emote: _chibiEmote,
                emoteSeq: _chibiEmoteSeq,
                height: stageH,
                onTap: () => _onChibiEmote('wave', vi),
                onEmote: (e) => _onChibiEmote(e, vi),
              ),
            ),
          ),
          const SizedBox(width: 16),

          // Right: Companion Conversation Card with history + voice + chat
          Expanded(
            flex: 6,
            child: PaperCard(
              padding: const EdgeInsets.all(14),
              radius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _voice.isListening
                              ? AppColors.pink
                              : AppColors.teal,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vi
                                  ? 'Trò chuyện cùng $doctorName'
                                  : 'Chat with $doctorName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.serif(
                                  size: 16.5, weight: FontWeight.w600),
                            ),
                            if (activeConv != null)
                              Text(
                                activeConv.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.sans(
                                  size: 11.2,
                                  color: AppColors.muted,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 3,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (_chibiEmotion != CompanionEmotion.neutral)
                                    Text(
                                      _chibiEmotion.label(vi: vi),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.sans(
                                        size: 10.8,
                                        weight: FontWeight.w600,
                                        color: (_chibiEmotion ==
                                                    CompanionEmotion.cry ||
                                                _chibiEmotion ==
                                                    CompanionEmotion.sad)
                                            ? const Color(0xFF3E78C9)
                                            : _chibiEmotion ==
                                                    CompanionEmotion.frustrated
                                                ? const Color(0xFFD95B38)
                                                : _chibiEmotion ==
                                                        CompanionEmotion.worried
                                                    ? const Color(0xFFC47B24)
                                                    : (_chibiEmotion ==
                                                                CompanionEmotion
                                                                    .dance ||
                                                            _chibiEmotion ==
                                                                CompanionEmotion
                                                                    .joy ||
                                                            _chibiEmotion ==
                                                                CompanionEmotion
                                                                    .love)
                                                        ? const Color(
                                                            0xFFD65187)
                                                        : AppColors.teal,
                                      ),
                                    ),
                                  Text(
                                    app.companionPersona.badgeLabel(vi: vi),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.sans(
                                      size: 10.5,
                                      weight: FontWeight.w600,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _showConversationHistorySheet(vi),
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.teal.withOpacity(0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.history_rounded,
                                  size: 14, color: AppColors.teal),
                              const SizedBox(width: 4),
                              Text(
                                totalConvs > 0
                                    ? (vi
                                        ? 'Lịch sử ($totalConvs)'
                                        : 'History ($totalConvs)')
                                    : (vi ? 'Lịch sử' : 'History'),
                                style: AppText.sans(
                                  size: 11,
                                  weight: FontWeight.w600,
                                  color: AppColors.teal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_doctorHistory.isNotEmpty ||
                          _doctorLastReply.isNotEmpty)
                        GestureDetector(
                          onTap: () => _startNewConversation(_AiMode.chibi3d),
                          child: Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.canvas,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.teal.withOpacity(0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.add_rounded,
                                    size: 14, color: AppColors.textSoft),
                                const SizedBox(width: 3),
                                Text(
                                  vi ? 'Mới' : 'New',
                                  style: AppText.sans(
                                    size: 11,
                                    weight: FontWeight.w600,
                                    color: AppColors.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (_doctorLastReply.isNotEmpty)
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: (_voice.isSpeaking
                                      ? AppColors.pink
                                      : AppColors.teal)
                                  .withOpacity(0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _voice.isSpeaking
                                      ? Icons.stop_rounded
                                      : Icons.volume_up_rounded,
                                  size: 15,
                                  color: _voice.isSpeaking
                                      ? AppColors.pink
                                      : AppColors.teal,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _voice.isSpeaking
                                      ? (vi ? 'Dừng' : 'Stop')
                                      : (vi ? 'Nghe lại' : 'Replay'),
                                  style: AppText.sans(
                                    size: 11,
                                    weight: FontWeight.w600,
                                    color: _voice.isSpeaking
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
                  const SizedBox(height: 10),
                  Divider(color: AppColors.teal.withOpacity(0.12), height: 1),
                  const SizedBox(height: 10),

                  // Multi-turn companion transcript area
                  Expanded(
                    child: (_doctorHistory.isEmpty &&
                            _doctorLastReply.isEmpty &&
                            _doctorLastUserMsg.isEmpty)
                        ? ListView(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.teal.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: AppColors.teal.withOpacity(0.2)),
                                ),
                                child: Text(
                                  vi
                                      ? 'Chào bạn nha! Mình là $doctorName — bạn đồng hành sức khỏe của bạn. Bạn có thể bấm nút Micro để trò chuyện trực tiếp hoặc gõ bất kỳ câu hỏi nào bên dưới.'
                                      : 'Hey there! I am $doctorName, your everyday health companion. Tap the microphone to talk aloud or type anything below.',
                                  style: AppText.sans(
                                    size: 13,
                                    height: 1.55,
                                    color: AppColors.textSoft,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                vi ? 'Gợi ý bắt đầu:' : 'Try asking:',
                                style: AppText.sans(
                                  size: 11.5,
                                  weight: FontWeight.w600,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: quickStarters
                                    .map((q) => InkWell(
                                          onTap: _chibiBusy
                                              ? null
                                              : () => _askChibi3d(vi, q),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 11, vertical: 7),
                                            decoration: BoxDecoration(
                                              color: AppColors.canvas,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: AppColors.teal
                                                      .withOpacity(0.25)),
                                            ),
                                            child: Text(
                                              q,
                                              style: AppText.sans(
                                                  size: 12,
                                                  color: AppColors.text),
                                            ),
                                          ),
                                        ))
                                    .toList(),
                              ),
                            ],
                          )
                        : ListView(
                            children: [
                              ..._doctorHistory.map((turn) {
                                final isUser = turn['role'] == 'user';
                                return Align(
                                  alignment: isUser
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 9),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 9),
                                    constraints:
                                        const BoxConstraints(maxWidth: 360),
                                    decoration: BoxDecoration(
                                      color: isUser
                                          ? AppColors.lavender.withOpacity(0.16)
                                          : AppColors.canvas,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: (isUser
                                                ? AppColors.lavender
                                                : AppColors.teal)
                                            .withOpacity(0.24),
                                      ),
                                    ),
                                    child: Text(
                                      turn['content'] ?? '',
                                      style: AppText.sans(
                                        size: 12.6,
                                        height: 1.48,
                                        color: AppColors.text,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                              if (_doctorHistory.isEmpty &&
                                  _doctorLastReply.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 9),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: AppColors.canvas,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: AppColors.teal.withOpacity(0.24)),
                                  ),
                                  child: Text(
                                    _doctorLastReply,
                                    style: AppText.sans(
                                      size: 12.6,
                                      height: 1.48,
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                              if (_chibiBusy)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.teal),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        vi
                                            ? '$doctorName đang suy nghĩ...'
                                            : '$doctorName is thinking...',
                                        style: AppText.sans(
                                            size: 12, color: AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),

                  const SizedBox(height: 10),
                  if (_micHandsFree)
                    Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.pink.withOpacity(0.11),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.pink.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.graphic_eq_rounded,
                              size: 14, color: AppColors.pink),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              vi
                                  ? 'Mic rảnh tay bật · Tự tắt sau 15s im lặng (bấm mic để tắt)'
                                  : 'Hands-free mic active · Auto-pauses after 15s silence',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.sans(
                                size: 10.8,
                                weight: FontWeight.w600,
                                color: AppColors.pink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isTalkingOrBusy) ...[
                    _buildVoiceFocusControls(vi, doctorName),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      _buildMicButton(vi),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _chibiCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _askChibi3d(vi),
                          style: AppText.sans(size: 13, color: AppColors.text),
                          decoration: InputDecoration(
                            hintText: vi
                                ? 'Nhắn hoặc nói với $doctorName...'
                                : 'Type or speak to $doctorName...',
                            hintStyle: AppText.sans(
                                size: 12.2, color: AppColors.muted),
                            filled: true,
                            fillColor: AppColors.canvas,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 13, vertical: 10),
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
                                  color: AppColors.teal, width: 1.4),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
                ],
              ),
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
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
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
    final app = context.watch<AppState>();
    final activeConv = app.findChatConversation(_activeAssistantConversationId);
    final totalConvs = app.chatConversations.length;
    return ListView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      children: [
        if (totalConvs > 0 || _exchanges.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.forum_outlined, size: 15, color: AppColors.teal),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  activeConv != null
                      ? activeConv.title
                      : (vi
                          ? 'Cuộc trò chuyện hiện tại'
                          : 'Current conversation'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showConversationHistorySheet(vi),
                icon: const Icon(Icons.history_rounded,
                    size: 14, color: AppColors.teal),
                label: Text(
                  vi ? 'Lịch sử ($totalConvs)' : 'History ($totalConvs)',
                  style: AppText.sans(
                    size: 11.2,
                    weight: FontWeight.w600,
                    color: AppColors.teal,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              if (_exchanges.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _startNewConversation(_AiMode.assistant),
                  icon: const Icon(Icons.add_rounded,
                      size: 14, color: AppColors.textSoft),
                  label: Text(
                    vi ? 'Mới' : 'New',
                    style: AppText.sans(
                      size: 11.2,
                      weight: FontWeight.w600,
                      color: AppColors.textSoft,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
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
                          horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.paper,
                        borderRadius: BorderRadius.circular(14),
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
    final app = context.watch<AppState>();
    final activeConv = app.findChatConversation(_activeDoctorConversationId);
    final totalConvs = app.chatConversations.length;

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
                  Expanded(
                    child: Text(
                      vi
                          ? 'Trợ lý Sức khỏe đang tìm thông tin…'
                          : 'Health Assistant is checking guidance…',
                      style: AppText.sans(size: 12, color: AppColors.muted),
                    ),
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
    final activeMic = _voice.isListening || _micHandsFree;
    return Tooltip(
      message: activeMic
          ? (vi
              ? 'Mic rảnh tay bật (tự tắt sau 15s im lặng) · Bấm để tắt'
              : 'Hands-free mic on (auto-off after 15s silence) · Tap to stop')
          : (vi
              ? 'Bật mic nói liên tục (tự tắt sau 15s im lặng)'
              : 'Enable hands-free mic (auto-off after 15s silence)'),
      child: Material(
        color: activeMic
            ? AppColors.pink
            : AppColors.lavender.withOpacity(0.18),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => _toggleVoiceInput(vi),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Icon(
              activeMic ? Icons.stop_rounded : Icons.mic_rounded,
              color: activeMic ? Colors.white : AppColors.lavender,
              size: 20,
            ),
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
