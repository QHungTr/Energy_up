import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../i18n/strings.dart';
import '../models/admin_models.dart';
import '../models/app_notification.dart';
import '../models/auth_user.dart';
import '../models/chat_conversation.dart';
import '../models/check_in.dart';
import '../models/friend_profile.dart';
import '../services/api_service.dart';
import '../services/browser_notification.dart';
import '../services/emotion_analyzer.dart';
import '../services/face_baseline_storage.dart';
import '../services/web_speech.dart';

/// Central app store — holds user data, persists locally with shared_preferences,
/// and authenticates / syncs with MongoDB Cloud via the EnergyUp REST API.
class AppState extends ChangeNotifier {
  static const _kCheckIns = 'angel.checkIns';
  static const _kLang = 'angel.lang';
  static const _kOnboarded = 'angel.onboarded';
  static const _kDailyReflections = 'angel.dailyReflections';
  static const _kChatConversations = 'angel.chatConversations';
  static const _kLegacyMigrated = 'angel.legacyMigrated';
  static const _kAuthToken = 'angel.authToken';
  static const _kAuthUser = 'angel.authUser';
  static const _kApiBaseUrl = 'angel.apiBaseUrl';
  static const _kDoctorName = 'angel.doctorName';
  static const _kGuestMode = 'angel.guestMode';
  static const _kAvatarDataUrl = 'angel.avatarDataUrl';
  static const _kCompanionPersona = 'angel.companionPersona';
  static const _kDailyReminderEnabled = 'angel.dailyReminderEnabled';
  static const _kDailyReminderHour = 'angel.dailyReminderHour';
  static const _kDailyReminderMinute = 'angel.dailyReminderMinute';
  static const _kEveningReflectionEnabled = 'angel.eveningReflectionEnabled';
  static const _kEveningReflectionHour = 'angel.eveningReflectionHour';
  static const _kEveningReflectionMinute = 'angel.eveningReflectionMinute';
  static const _kJournalPromptsEnabled = 'angel.journalPromptsEnabled';
  static const _kAutoSpeakEnabled = 'angel.autoSpeakEnabled';
  static const _kHapticsEnabled = 'angel.hapticsEnabled';
  static const _kShowAuraFrame = 'angel.showAuraFrame';
  static const _kShareScoreLocal = 'angel.shareScoreLocal';
  static const _kAutoEncourageLowFriends = 'angel.autoEncourageLowFriends';
  static const _kDeviceNotificationsEnabled = 'angel.deviceNotificationsEnabled';
  static const _kFriendLowEnergyAlertsEnabled = 'angel.friendLowEnergyAlertsEnabled';
  static const _kLastGreetingSlotKey = 'angel.lastGreetingSlotKey';
  static const _kTextScale = 'angel.textScale';
  static const _kRememberMe = 'angel.rememberMe';
  static const _kRememberMethod = 'angel.rememberMethod';
  static const _kRememberIdentifier = 'angel.rememberIdentifier';
  static const _kRememberPassword = 'angel.rememberPassword';
  static const _kRememberPhone = 'angel.rememberPhone';
  static const _kFaceCalibrated = 'angel.faceCalibrated';

  SharedPreferences? _prefs;
  late final ApiService _api;

  Lang _lang = Lang.vi; // Vietnamese is the default; users can switch to English
  bool _onboarded = false;
  bool _guestMode = false;
  String _doctorName = '';
  String _avatarDataUrl = '';
  CompanionPersona _companionPersona = const CompanionPersona();
  bool _dailyReminderEnabled = true;
  int _dailyReminderHour = 8;
  int _dailyReminderMinute = 0;
  bool _eveningReflectionEnabled = false;
  int _eveningReflectionHour = 21;
  int _eveningReflectionMinute = 0;
  bool _journalPromptsEnabled = true;
  bool _autoSpeakEnabled = true;
  bool _hapticsEnabled = true;
  bool _showAuraFrame = true;
  bool _shareScoreLocal = true;
  bool _autoEncourageLowFriends = true;
  bool _deviceNotificationsEnabled = true;
  bool _friendLowEnergyAlertsEnabled = true;
  double _textScale = 1.0;
  String _lastGreetingSlotKey = '';
  bool _rememberMe = false;
  String _rememberedMethod = 'email';
  String _rememberedIdentifier = '';
  String _rememberedPassword = '';
  String _rememberedPhone = '';
  bool _faceCalibrated = false;
  final List<AppNotificationItem> _notifications = [];
  AppNotificationItem? _activeBannerNotification;
  final Set<String> _notifiedLowFriendKeys = {};
  String _dismissedDailyReminderDate = '';
  String _dismissedEveningReminderDate = '';
  final List<CheckIn> _checkIns = [];
  // date (YYYY-MM-DD) -> end-of-day reflection text
  final Map<String, String> _dailyReflections = {};
  final List<ChatConversation> _chatConversations = [];

  AuthUser? _user;
  String? _token;
  bool _syncing = false;
  String? _lastSyncError;
  DateTime? _lastSyncedAt;
  String _apiBaseUrl = ApiConfig.defaultBaseUrl;
  FriendProfile? _myFriendProfile;
  final List<FriendProfile> _friends = [];
  final List<FriendProfile> _incomingFriendRequests = [];
  final List<FriendProfile> _outgoingFriendRequests = [];
  final List<FriendEncouragement> _friendEncouragements = [];
  final List<GroupEnergyPet> _petGroups = [];
  final Set<String> _autoEncouragedTodayKeys = {};
  final List<String> _lastAutoEncouragedNames = [];
  bool _friendsLoading = false;
  String? _friendsError;
  AdminOverview? _adminOverview;
  bool _adminLoading = false;
  String? _adminError;

  AppState({ApiService? apiService}) {
    _api = apiService ?? ApiService(baseUrl: _apiBaseUrl);
    _apiBaseUrl = _api.baseUrl;
  }

  Lang get lang => _lang;
  Strings get s => stringsFor(_lang);
  bool get onboarded => _onboarded;
  String get customDoctorName => _doctorName;
  String get avatarDataUrl =>
      _avatarDataUrl.isNotEmpty ? _avatarDataUrl : (_user?.avatar ?? '');
  bool get rememberMe => _rememberMe;
  String get rememberedMethod => _rememberedMethod;
  String get rememberedIdentifier => _rememberedIdentifier;
  String get rememberedPassword => _rememberedPassword;
  String get rememberedPhone => _rememberedPhone;
  CompanionPersona get companionPersona => _companionPersona;
  bool get dailyReminderEnabled => _dailyReminderEnabled;
  int get dailyReminderHour => _dailyReminderHour;
  int get dailyReminderMinute => _dailyReminderMinute;
  bool get eveningReflectionEnabled => _eveningReflectionEnabled;
  int get eveningReflectionHour => _eveningReflectionHour;
  int get eveningReflectionMinute => _eveningReflectionMinute;
  bool get journalPromptsEnabled => _journalPromptsEnabled;
  bool get autoSpeakEnabled => _autoSpeakEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get showAuraFrame => _showAuraFrame;
  bool get faceCalibrated => _faceCalibrated;
  bool get isAdmin => isAuthenticated && (_user?.isAdmin ?? false);
  AdminOverview? get adminOverview => _adminOverview;
  bool get adminLoading => _adminLoading;
  String? get adminError => _adminError;
  bool get shareScoreWithFriends =>
      isAuthenticated ? (_user?.shareScore ?? _shareScoreLocal) : _shareScoreLocal;
  bool get deviceNotificationsEnabled => _deviceNotificationsEnabled;
  bool get friendLowEnergyAlertsEnabled => _friendLowEnergyAlertsEnabled;
  double get textScale => _textScale;
  String get browserNotificationPermission =>
      BrowserNotificationService.permissionStatus;
  List<AppNotificationItem> get notifications =>
      List.unmodifiable(_notifications);
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.read).length;
  AppNotificationItem? get activeBannerNotification =>
      _activeBannerNotification;

  String formatClock12h(int hour, int minute) {
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    return '$h12:$mm $suffix';
  }

  String get formattedDailyReminderTime =>
      formatClock12h(_dailyReminderHour, _dailyReminderMinute);

  String get formattedEveningReflectionTime =>
      formatClock12h(_eveningReflectionHour, _eveningReflectionMinute);

  bool get isDailyReminderDue {
    if (!_dailyReminderEnabled || todayCheckIns.isNotEmpty) return false;
    final now = DateTime.now();
    if (_dismissedDailyReminderDate == _today) return false;
    final nowMins = now.hour * 60 + now.minute;
    final targetMins = _dailyReminderHour * 60 + _dailyReminderMinute;
    return nowMins >= targetMins;
  }

  bool get isEveningReflectionDue {
    if (!_eveningReflectionEnabled || _dailyReflections.containsKey(_today)) {
      return false;
    }
    final now = DateTime.now();
    if (_dismissedEveningReminderDate == _today) return false;
    final nowMins = now.hour * 60 + now.minute;
    final targetMins = _eveningReflectionHour * 60 + _eveningReflectionMinute;
    return nowMins >= targetMins;
  }

  String doctorDisplayName({bool? isVi}) {
    final trimmed = _doctorName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final vi = isVi ?? (_lang == Lang.vi);
    return vi ? 'Bác sĩ của bạn' : 'Your Doctor';
  }

  AuthUser? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty && _user != null;
  bool get isGuest => _guestMode && !isAuthenticated;
  bool get canAccessApp => isAuthenticated || isGuest;
  bool get syncing => _syncing;
  String? get lastSyncError => _lastSyncError;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String get apiBaseUrl => _apiBaseUrl;
  FriendProfile? get myFriendProfile => _myFriendProfile;
  List<FriendProfile> get friends => List.unmodifiable(_friends);
  List<FriendProfile> get incomingFriendRequests =>
      List.unmodifiable(_incomingFriendRequests);
  List<FriendProfile> get outgoingFriendRequests =>
      List.unmodifiable(_outgoingFriendRequests);
  bool get friendsLoading => _friendsLoading;
  String? get friendsError => _friendsError;
  List<FriendEncouragement> get friendEncouragements =>
      List.unmodifiable(_friendEncouragements);
  List<FriendEncouragement> get incomingEncouragements =>
      List.unmodifiable(_friendEncouragements.where((e) => !e.isMine));
  List<GroupEnergyPet> get petGroups => List.unmodifiable(_petGroups);
  bool get autoEncourageLowFriends => _autoEncourageLowFriends;
  List<String> get lastAutoEncouragedNames =>
      List.unmodifiable(_lastAutoEncouragedNames);

  /// All user check-ins, most recent first by date+time.
  List<CheckIn> get checkIns => List.unmodifiable(_checkIns);

  /// AI conversation threads ordered newest first (synced with MongoDB Atlas).
  List<ChatConversation> get chatConversations =>
      List.unmodifiable(_chatConversations);

  ChatConversation? findChatConversation(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in _chatConversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  String get _today => dateKey(DateTime.now());

  /// Check-ins recorded today.
  List<CheckIn> get todayCheckIns =>
      _checkIns.where((c) => c.date == _today).toList()
        ..sort((a, b) => a.time.compareTo(b.time));

  /// Check-ins recorded on a given `YYYY-MM-DD` date.
  List<CheckIn> checkInsOn(String date) =>
      _checkIns.where((c) => c.date == date).toList()
        ..sort((a, b) => a.time.compareTo(b.time));

  Set<String> get _checkInDates => _checkIns.map((c) => c.date).toSet();

  /// Days checked in in a row, counting back from today. If today has no
  /// check-in yet, the streak still counts through yesterday so an
  /// in-progress streak doesn't look broken before the day ends.
  int get currentStreak {
    final dates = _checkInDates;
    if (dates.isEmpty) return 0;
    var cursor = DateTime.now();
    if (!dates.contains(dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (dates.contains(dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Longest streak ever reached — kept so milestones stay unlocked even
  /// after the current streak resets.
  int get longestStreak {
    final dates = _checkInDates.toList()..sort();
    if (dates.isEmpty) return 0;
    var longest = 1;
    var current = 1;
    for (var i = 1; i < dates.length; i++) {
      final gap = DateTime.parse(dates[i]).difference(DateTime.parse(dates[i - 1])).inDays;
      current = gap == 1 ? current + 1 : 1;
      if (current > longest) longest = current;
    }
    return longest;
  }

  Map<String, String> get dailyReflections => Map.unmodifiable(_dailyReflections);

  String get _checkInsStorageKey =>
      _user != null ? '$_kCheckIns.${_user!.id}' : _kCheckIns;

  String get _reflectionsStorageKey =>
      _user != null ? '$_kDailyReflections.${_user!.id}' : _kDailyReflections;

  String get _chatsStorageKey =>
      _user != null ? '$_kChatConversations.${_user!.id}' : _kChatConversations;

  String get _personaStorageKey =>
      _user != null ? '$_kCompanionPersona.${_user!.id}' : _kCompanionPersona;

  String get _avatarStorageKey =>
      _user != null ? '$_kAvatarDataUrl.${_user!.id}' : _kAvatarDataUrl;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final prefs = _prefs!;

    final savedUrl = prefs.getString(_kApiBaseUrl);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      final normalized = ApiConfig.normalize(savedUrl);
      final low = normalized.toLowerCase();
      final isStaleLocalhost = WebSpeechBridge.isPublicHttps &&
          (low.startsWith('http://localhost') ||
              low.startsWith('http://127.0.0.1'));
      final isLegacyNetlify = low == 'https://energyup-doctor.netlify.app';
      if (!isStaleLocalhost && !isLegacyNetlify) {
        _apiBaseUrl = normalized;
        _api.baseUrl = _apiBaseUrl;
      } else {
        await prefs.remove(_kApiBaseUrl);
      }
    }

    _onboarded = prefs.getBool(_kOnboarded) ?? false;
    _guestMode = prefs.getBool(_kGuestMode) ?? false;
    // Default to Vietnamese; only switch to English if the user explicitly chose it.
    _lang = (prefs.getString(_kLang) == 'en') ? Lang.en : Lang.vi;
    _doctorName = (prefs.getString(_kDoctorName) ?? '').trim();
    _dailyReminderEnabled = prefs.getBool(_kDailyReminderEnabled) ?? true;
    _dailyReminderHour = prefs.getInt(_kDailyReminderHour) ?? 8;
    _dailyReminderMinute = prefs.getInt(_kDailyReminderMinute) ?? 0;
    _eveningReflectionEnabled =
        prefs.getBool(_kEveningReflectionEnabled) ?? false;
    _eveningReflectionHour = prefs.getInt(_kEveningReflectionHour) ?? 21;
    _eveningReflectionMinute = prefs.getInt(_kEveningReflectionMinute) ?? 0;
    _journalPromptsEnabled = prefs.getBool(_kJournalPromptsEnabled) ?? true;
    _autoSpeakEnabled = prefs.getBool(_kAutoSpeakEnabled) ?? true;
    _hapticsEnabled = prefs.getBool(_kHapticsEnabled) ?? true;
    _showAuraFrame = prefs.getBool(_kShowAuraFrame) ?? true;
    _shareScoreLocal = prefs.getBool(_kShareScoreLocal) ?? true;
    _autoEncourageLowFriends = prefs.getBool(_kAutoEncourageLowFriends) ?? true;
    _deviceNotificationsEnabled =
        prefs.getBool(_kDeviceNotificationsEnabled) ?? true;
    _friendLowEnergyAlertsEnabled =
        prefs.getBool(_kFriendLowEnergyAlertsEnabled) ?? true;
    _textScale = (prefs.getDouble(_kTextScale) ?? 1.0).clamp(0.85, 1.30);
    _faceCalibrated = (prefs.getBool(_kFaceCalibrated) ?? false) ||
        FaceBaselineStorage.hasSavedBaseline();
    if (_faceCalibrated && prefs.getBool(_kFaceCalibrated) != true) {
      unawaited(prefs.setBool(_kFaceCalibrated, true));
    }
    _lastGreetingSlotKey = prefs.getString(_kLastGreetingSlotKey) ?? '';
    _rememberMe = prefs.getBool(_kRememberMe) ?? false;
    _rememberedMethod = prefs.getString(_kRememberMethod) ?? 'email';
    if (_rememberMe) {
      _rememberedIdentifier = prefs.getString(_kRememberIdentifier) ?? '';
      _rememberedPassword = prefs.getString(_kRememberPassword) ?? '';
      _rememberedPhone = prefs.getString(_kRememberPhone) ?? '';
    } else {
      _rememberedIdentifier = '';
      _rememberedPassword = '';
      _rememberedPhone = '';
    }

    _token = prefs.getString(_kAuthToken);
    final rawUser = prefs.getString(_kAuthUser);
    if (rawUser != null && _token != null && _token!.isNotEmpty) {
      try {
        _user = AuthUser.fromJson(jsonDecode(rawUser) as Map<String, dynamic>);
      } catch (_) {
        _token = null;
        _user = null;
      }
    }

    _loadLocalDataForCurrentScope();
    notifyListeners();

    // Refresh profile & cloud data in the background without blocking startup.
    if (isAuthenticated) {
      unawaited(_refreshSessionAndSync());
    }
  }

  void _loadLocalDataForCurrentScope() {
    final prefs = _prefs;
    if (prefs == null) return;

    _checkIns.clear();
    _dailyReflections.clear();
    _chatConversations.clear();
    _companionPersona = const CompanionPersona();
    _avatarDataUrl =
        (prefs.getString(_avatarStorageKey) ?? _user?.avatar ?? '').trim();

    final rawPersona = prefs.getString(_personaStorageKey);
    if (rawPersona != null) {
      try {
        _companionPersona = CompanionPersona.fromJson(
          jsonDecode(rawPersona) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    final raw = prefs.getString(_checkInsStorageKey);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        _checkIns.addAll(
          list.map((e) => CheckIn.fromJson(e as Map<String, dynamic>)),
        );
      } catch (_) {}
    }

    final rawDaily = prefs.getString(_reflectionsStorageKey);
    if (rawDaily != null) {
      try {
        final map = jsonDecode(rawDaily) as Map<String, dynamic>;
        _dailyReflections.addAll(map.map((k, v) => MapEntry(k, v.toString())));
      } catch (_) {}
    }

    final rawChats = prefs.getString(_chatsStorageKey);
    if (rawChats != null) {
      try {
        final list = jsonDecode(rawChats) as List;
        _chatConversations.addAll(
          list
              .whereType<Map<String, dynamic>>()
              .map(ChatConversation.fromJson)
              .where((c) => c.id.isNotEmpty),
        );
      } catch (_) {}
    }

    // Preserve any pre-auth legacy data once for the first user who signs in.
    if (_user != null && !(prefs.getBool(_kLegacyMigrated) ?? false)) {
      final legacyRaw = prefs.getString(_kCheckIns);
      if (legacyRaw != null) {
        try {
          final existingIds = _checkIns.map((c) => c.id).toSet();
          final legacyList = (jsonDecode(legacyRaw) as List)
              .map((e) => CheckIn.fromJson(e as Map<String, dynamic>));
          for (final item in legacyList) {
            if (existingIds.add(item.id)) {
              _checkIns.add(item);
            }
          }
        } catch (_) {}
      }
      final legacyDaily = prefs.getString(_kDailyReflections);
      if (legacyDaily != null) {
        try {
          final map = jsonDecode(legacyDaily) as Map<String, dynamic>;
          for (final entry in map.entries) {
            _dailyReflections.putIfAbsent(entry.key, () => entry.value.toString());
          }
        } catch (_) {}
      }
      final legacyChats = prefs.getString(_kChatConversations);
      if (legacyChats != null) {
        try {
          final existingChatIds = _chatConversations.map((c) => c.id).toSet();
          final legacyList = (jsonDecode(legacyChats) as List)
              .whereType<Map<String, dynamic>>()
              .map(ChatConversation.fromJson)
              .where((c) => c.id.isNotEmpty);
          for (final conv in legacyList) {
            if (existingChatIds.add(conv.id)) {
              _chatConversations.add(conv);
            }
          }
        } catch (_) {}
      }
    }
    _sortChatConversations();
  }

  Future<void> setApiBaseUrl(String url) async {
    final normalized = ApiConfig.normalize(url);
    if (normalized.isEmpty) return;
    _apiBaseUrl = normalized;
    _api.baseUrl = normalized;
    await _prefs?.setString(_kApiBaseUrl, normalized);
    notifyListeners();
  }

  Future<void> setLang(Lang lang) async {
    if (_lang == lang) return;
    _lang = lang;
    final code = lang == Lang.vi ? 'vi' : 'en';
    await _prefs?.setString(_kLang, code);
    if (_user != null) {
      _user = _user!.copyWith(lang: code);
      await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
    }
    notifyListeners();

    if (isAuthenticated) {
      unawaited(
        _api.updateProfile(_token!, lang: code).catchError((_) => _user!),
      );
    }
  }

  Future<void> setDoctorName(String name) async {
    final cleaned = name.trim();
    if (_doctorName == cleaned) return;
    _doctorName = cleaned;
    if (cleaned.isEmpty) {
      await _prefs?.remove(_kDoctorName);
    } else {
      await _prefs?.setString(_kDoctorName, cleaned);
    }
    notifyListeners();
  }

  Future<void> setAvatarDataUrl(String dataUrl) async {
    final cleaned = dataUrl.trim();
    _avatarDataUrl = cleaned;
    if (cleaned.isEmpty) {
      await _prefs?.remove(_avatarStorageKey);
    } else {
      await _prefs?.setString(_avatarStorageKey, cleaned);
    }
    if (_user != null) {
      _user = _user!.copyWith(avatar: cleaned);
      await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
    }
    notifyListeners();

    if (isAuthenticated && _token != null) {
      try {
        final updated = await _api.updateProfile(_token!, avatar: cleaned);
        _user = updated;
        await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<bool> updateUserName(
    String newName, {
    String? username,
    String? fullName,
    String? firstName,
  }) async {
    final resolvedFull =
        (fullName != null && fullName.trim().isNotEmpty) ? fullName.trim() : newName.trim();
    final resolvedUser =
        (username != null && username.trim().isNotEmpty)
            ? username.trim()
            : firstName?.trim();
    if (resolvedFull.length < 2) return false;
    if (isAuthenticated && _token != null) {
      final updated = await _api.updateProfile(
        _token!,
        name: resolvedFull,
        fullName: resolvedFull,
        username: (resolvedUser != null && resolvedUser.length >= 2)
            ? resolvedUser
            : null,
        firstName: resolvedUser,
      );
      _user = updated;
      await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> completeOnboarding() async {
    _onboarded = true;
    await _prefs?.setBool(_kOnboarded, true);
    notifyListeners();
  }

  /// Lets anyone test the full EnergyUp app immediately in Guest Mode
  /// (stores check-ins, reflections, and doctor name locally on-device).
  Future<void> continueAsGuest() async {
    _guestMode = true;
    _onboarded = true;
    _token = null;
    _user = null;
    _lastSyncError = null;
    await _prefs?.setBool(_kGuestMode, true);
    await _prefs?.setBool(_kOnboarded, true);
    _loadLocalDataForCurrentScope();
    notifyListeners();
  }

  Future<void> saveRememberedLogin({
    required bool remember,
    String method = 'email',
    String identifier = '',
    String password = '',
    String phone = '',
  }) async {
    _rememberMe = remember;
    if (remember) {
      _rememberedMethod = method == 'phone' ? 'phone' : 'email';
      if (identifier.trim().isNotEmpty) {
        _rememberedIdentifier = identifier.trim();
      }
      if (password.isNotEmpty) {
        _rememberedPassword = password;
      }
      if (phone.trim().isNotEmpty) {
        _rememberedPhone = phone.trim();
      }
      await _prefs?.setBool(_kRememberMe, true);
      await _prefs?.setString(_kRememberMethod, _rememberedMethod);
      await _prefs?.setString(_kRememberIdentifier, _rememberedIdentifier);
      await _prefs?.setString(_kRememberPassword, _rememberedPassword);
      await _prefs?.setString(_kRememberPhone, _rememberedPhone);
    } else {
      _rememberedMethod = 'email';
      _rememberedIdentifier = '';
      _rememberedPassword = '';
      _rememberedPhone = '';
      await _prefs?.setBool(_kRememberMe, false);
      await _prefs?.remove(_kRememberMethod);
      await _prefs?.remove(_kRememberIdentifier);
      await _prefs?.remove(_kRememberPassword);
      await _prefs?.remove(_kRememberPhone);
    }
    notifyListeners();
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final result = await _api.login(email: email.trim(), password: password);
    await _applyAuthResult(result);
  }

  Future<EmailRegisterResult> register({
    required String name,
    String? username,
    String? fullName,
    String? firstName,
    required String email,
    required String password,
  }) async {
    final result = await _api.register(
      name: name.trim(),
      username: username?.trim(),
      fullName: fullName?.trim(),
      firstName: firstName?.trim(),
      email: email.trim(),
      password: password,
      lang: _lang == Lang.vi ? 'vi' : 'en',
    );
    if (!result.requiresEmailVerification && result.authResult != null) {
      await _applyAuthResult(result.authResult!);
    }
    return result;
  }

  Future<EmailRegisterResult> resendVerificationEmail(String email) {
    return _api.resendVerificationEmail(email: email.trim());
  }

  Future<void> verifyEmailByUrl(String url) {
    return _api.verifyEmailByUrl(url);
  }

  Future<PhoneOtpRequestResult> requestPhoneOtp({
    required String phone,
    required bool isRegister,
    String? name,
  }) {
    return _api.requestPhoneOtp(
      phone: phone.trim(),
      isRegister: isRegister,
      name: name?.trim(),
      lang: _lang == Lang.vi ? 'vi' : 'en',
    );
  }

  Future<void> verifyPhoneOtp({
    required String phone,
    required String otp,
  }) async {
    final result = await _api.verifyPhoneOtp(
      phone: phone.trim(),
      otp: otp.trim(),
    );
    await _applyAuthResult(result);
  }

  Future<void> _applyAuthResult(AuthResult result) async {
    _guestMode = false;
    _token = result.token;
    _user = result.user;
    _lastSyncError = null;

    await _prefs?.remove(_kGuestMode);
    await _prefs?.setString(_kAuthToken, _token!);
    await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));

    // Apply saved language preference from the user profile.
    final userLang = result.user.lang == 'en' ? Lang.en : Lang.vi;
    if (_lang != userLang) {
      _lang = userLang;
      await _prefs?.setString(_kLang, result.user.lang);
    }

    _loadLocalDataForCurrentScope();
    notifyListeners();

    // Sync local + cloud data from MongoDB Atlas right after sign-in.
    await _reconcileAvatarWithServer();
    await syncWithCloud();
    unawaited(loadFriends());
  }

  Future<void> _reconcileAvatarWithServer() async {
    if (!isAuthenticated || _token == null || _user == null) return;
    final local = _avatarDataUrl.trim();
    final remote = (_user!.avatar ?? '').trim();
    if (local.isNotEmpty && remote.isEmpty) {
      try {
        final updated = await _api.updateProfile(_token!, avatar: local);
        _user = updated;
        await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
        notifyListeners();
      } catch (_) {}
    } else if (local.isEmpty && remote.isNotEmpty) {
      _avatarDataUrl = remote;
      await _prefs?.setString(_avatarStorageKey, remote);
      notifyListeners();
    }
  }

  Future<void> _refreshSessionAndSync() async {
    if (!isAuthenticated) return;
    try {
      final freshUser = await _api.fetchMe(_token!);
      _user = freshUser;
      await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
      await _reconcileAvatarWithServer();
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await logout();
        return;
      }
      _lastSyncError = e.message;
      notifyListeners();
      return;
    } catch (_) {
      return;
    }

    await syncWithCloud();
  }

  /// Synchronizes local check-ins & daily reflections with MongoDB Cloud.
  Future<bool> syncWithCloud() async {
    if (!isAuthenticated || _syncing) return false;
    _syncing = true;
    _lastSyncError = null;
    notifyListeners();

    try {
      final merged = await _api.syncCloudData(
        _token!,
        checkIns: _checkIns,
        dailyReflections: _dailyReflections,
        chatConversations: _chatConversations,
      );

      _checkIns
        ..clear()
        ..addAll(merged.checkIns);
      _dailyReflections
        ..clear()
        ..addAll(merged.dailyReflections);
      _chatConversations
        ..clear()
        ..addAll(merged.chatConversations);
      _sortChatConversations();

      await _persistCheckIns();
      await _persistDailyReflections();
      await _persistChatConversations();
      await _prefs?.setBool(_kLegacyMigrated, true);

      _lastSyncedAt = DateTime.now();
      _syncing = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _syncing = false;
      if (e.statusCode == 401) {
        await logout();
        return false;
      }
      _lastSyncError = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _syncing = false;
      _lastSyncError = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    _guestMode = false;
    _token = null;
    _user = null;
    _syncing = false;
    _lastSyncError = null;
    _lastSyncedAt = null;
    _checkIns.clear();
    _dailyReflections.clear();
    _chatConversations.clear();
    _companionPersona = const CompanionPersona();
    _avatarDataUrl = '';
    _myFriendProfile = null;
    _friends.clear();
    _incomingFriendRequests.clear();
    _outgoingFriendRequests.clear();
    _friendEncouragements.clear();
    _petGroups.clear();
    _autoEncouragedTodayKeys.clear();
    _lastAutoEncouragedNames.clear();
    _friendsLoading = false;
    _friendsError = null;
    _adminOverview = null;
    _adminLoading = false;
    _adminError = null;

    await _prefs?.remove(_kGuestMode);
    await _prefs?.remove(_kAuthToken);
    await _prefs?.remove(_kAuthUser);
    notifyListeners();
  }

  Future<void> addCheckIn(CheckIn checkIn) async {
    _checkIns.add(checkIn);
    await _persistCheckIns();
    notifyListeners();

    if (isAuthenticated) {
      unawaited(_pushCheckInToCloud(checkIn));
    }
  }

  Future<void> updateCheckIn(CheckIn checkIn) async {
    final idx = _checkIns.indexWhere((c) => c.id == checkIn.id);
    if (idx >= 0) {
      _checkIns[idx] = checkIn;
    } else {
      _checkIns.add(checkIn);
    }
    await _persistCheckIns();
    notifyListeners();

    if (isAuthenticated) {
      unawaited(_pushCheckInToCloud(checkIn));
    }
  }

  Future<void> deleteCheckIn(String checkInId) async {
    _checkIns.removeWhere((c) => c.id == checkInId);
    await _persistCheckIns();
    notifyListeners();

    if (isAuthenticated && _token != null) {
      try {
        await _api.deleteCheckIn(_token!, checkInId);
        _lastSyncedAt = DateTime.now();
        _lastSyncError = null;
        notifyListeners();
      } on ApiException catch (e) {
        _lastSyncError = e.message;
        notifyListeners();
      } catch (_) {}
    }
  }

  /// Removes every check-in (and any end-of-day reflection) recorded today,
  /// preserving earlier days' history and syncing deletions to MongoDB Atlas.
  Future<void> clearTodayCheckIns() async {
    final idsToDelete = todayCheckIns.map((c) => c.id).toList();
    final hadReflection = _dailyReflections.remove(_today) != null;
    if (idsToDelete.isEmpty && !hadReflection) return;

    _checkIns.removeWhere((c) => c.date == _today);
    await _persistCheckIns();
    if (hadReflection) {
      await _persistDailyReflections();
    }
    notifyListeners();

    if (isAuthenticated && _token != null) {
      try {
        for (final id in idsToDelete) {
          await _api.deleteCheckIn(_token!, id);
        }
        if (hadReflection) {
          await _api.deleteDailyReflection(_token!, _today);
        }
        _lastSyncedAt = DateTime.now();
        _lastSyncError = null;
        notifyListeners();
      } on ApiException catch (e) {
        _lastSyncError = e.message;
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _pushCheckInToCloud(CheckIn checkIn) async {
    try {
      await _api.upsertCheckIn(_token!, checkIn);
      _lastSyncedAt = DateTime.now();
      _lastSyncError = null;
      notifyListeners();
    } on ApiException catch (e) {
      _lastSyncError = e.message;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> saveDailyReflection(String reflectionText, {String? date}) async {
    final trimmed = reflectionText.trim();
    final targetDate = (date != null && date.trim().isNotEmpty) ? date.trim() : _today;
    if (trimmed.isNotEmpty) {
      _dailyReflections[targetDate] = reflectionText;
      await _persistDailyReflections();
      notifyListeners();

      if (isAuthenticated) {
        unawaited(_pushReflectionToCloud(targetDate, reflectionText));
      }
      return;
    }
    notifyListeners();
  }

  Future<void> deleteDailyReflection({String? date}) async {
    final targetDate = (date != null && date.trim().isNotEmpty) ? date.trim() : _today;
    if (_dailyReflections.remove(targetDate) == null) return;
    await _persistDailyReflections();
    notifyListeners();

    if (isAuthenticated && _token != null) {
      try {
        await _api.deleteDailyReflection(_token!, targetDate);
        _lastSyncedAt = DateTime.now();
        _lastSyncError = null;
        notifyListeners();
      } on ApiException catch (e) {
        _lastSyncError = e.message;
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _pushReflectionToCloud(String date, String text) async {
    try {
      await _api.saveDailyReflection(_token!, date: date, text: text);
      _lastSyncedAt = DateTime.now();
      _lastSyncError = null;
      notifyListeners();
    } on ApiException catch (e) {
      _lastSyncError = e.message;
      notifyListeners();
    } catch (_) {}
  }

  /// Appends a completed user+AI exchange into an existing or new conversation,
  /// saves it locally, and syncs directly to MongoDB Atlas when authenticated.
  Future<ChatConversation> appendAiChatTurn({
    String? conversationId,
    required String mode,
    required String doctorName,
    required String lang,
    required String userMessage,
    required String assistantMessage,
    String emote = '',
    String modelMode = '',
  }) async {
    final now = DateTime.now();
    final idx = conversationId != null
        ? _chatConversations.indexWhere((c) => c.id == conversationId)
        : -1;

    final userTurn = ChatTurn(
      id: 'u_${now.microsecondsSinceEpoch}',
      role: 'user',
      content: userMessage.trim(),
      timestamp: now,
    );
    final aiTurn = ChatTurn(
      id: 'a_${now.microsecondsSinceEpoch + 1}',
      role: 'assistant',
      content: assistantMessage.trim(),
      emote: emote,
      modelMode: modelMode,
      timestamp: now.add(const Duration(milliseconds: 1)),
    );

    final ChatConversation updated;
    if (idx >= 0) {
      final existing = _chatConversations[idx];
      final combined = List<ChatTurn>.from(existing.messages)
        ..add(userTurn)
        ..add(aiTurn);
      if (combined.length > 120) {
        combined.removeRange(0, combined.length - 120);
      }
      updated = existing.copyWith(
        doctorName: doctorName,
        lang: lang,
        messages: combined,
        updatedAt: now,
      );
      _chatConversations[idx] = updated;
    } else {
      updated = ChatConversation(
        id: 'conv_${now.microsecondsSinceEpoch}',
        mode: mode == 'assistant' ? 'assistant' : 'chibi3d',
        title: ChatConversation.deriveTitle(userMessage),
        doctorName: doctorName,
        lang: lang,
        messages: [userTurn, aiTurn],
        createdAt: now,
        updatedAt: now,
      );
      _chatConversations.insert(0, updated);
    }

    _sortChatConversations();
    await _persistChatConversations();
    notifyListeners();

    if (isAuthenticated && _token != null) {
      unawaited(_pushChatConversationToCloud(updated));
    }
    return updated;
  }

  Future<void> setDailyReminder({
    bool? enabled,
    int? hour,
    int? minute,
  }) async {
    if (enabled != null) {
      _dailyReminderEnabled = enabled;
      await _prefs?.setBool(_kDailyReminderEnabled, enabled);
    }
    if (hour != null) {
      _dailyReminderHour = hour.clamp(0, 23);
      await _prefs?.setInt(_kDailyReminderHour, _dailyReminderHour);
    }
    if (minute != null) {
      _dailyReminderMinute = minute.clamp(0, 59);
      await _prefs?.setInt(_kDailyReminderMinute, _dailyReminderMinute);
    }
    _dismissedDailyReminderDate = '';
    notifyListeners();
  }

  Future<void> setEveningReflection({
    bool? enabled,
    int? hour,
    int? minute,
  }) async {
    if (enabled != null) {
      _eveningReflectionEnabled = enabled;
      await _prefs?.setBool(_kEveningReflectionEnabled, enabled);
    }
    if (hour != null) {
      _eveningReflectionHour = hour.clamp(0, 23);
      await _prefs?.setInt(_kEveningReflectionHour, _eveningReflectionHour);
    }
    if (minute != null) {
      _eveningReflectionMinute = minute.clamp(0, 59);
      await _prefs?.setInt(_kEveningReflectionMinute, _eveningReflectionMinute);
    }
    _dismissedEveningReminderDate = '';
    notifyListeners();
  }

  Future<void> setJournalPromptsEnabled(bool enabled) async {
    _journalPromptsEnabled = enabled;
    await _prefs?.setBool(_kJournalPromptsEnabled, enabled);
    notifyListeners();
  }

  Future<void> setAutoSpeakEnabled(bool enabled) async {
    _autoSpeakEnabled = enabled;
    await _prefs?.setBool(_kAutoSpeakEnabled, enabled);
    notifyListeners();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _hapticsEnabled = enabled;
    await _prefs?.setBool(_kHapticsEnabled, enabled);
    notifyListeners();
  }

  Future<void> setShowAuraFrame(bool enabled) async {
    _showAuraFrame = enabled;
    await _prefs?.setBool(_kShowAuraFrame, enabled);
    notifyListeners();
  }

  Future<void> setFaceCalibrated(bool calibrated) async {
    if (_faceCalibrated == calibrated) return;
    _faceCalibrated = calibrated;
    if (!calibrated) {
      FaceBaselineStorage.clearBaseline();
    }
    await _prefs?.setBool(_kFaceCalibrated, calibrated);
    notifyListeners();
  }

  Future<void> setShareScoreWithFriends(bool enabled) async {
    _shareScoreLocal = enabled;
    await _prefs?.setBool(_kShareScoreLocal, enabled);
    if (_user != null) {
      _user = _user!.copyWith(shareScore: enabled);
      await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
    }
    notifyListeners();

    if (isAuthenticated && _token != null) {
      try {
        final updated = await _api.updateProfile(_token!, shareScore: enabled);
        if (updated.id.isNotEmpty) {
          _user = updated;
          await _prefs?.setString(_kAuthUser, jsonEncode(_user!.toJson()));
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  void dismissDailyReminderBanner() {
    _dismissedDailyReminderDate = _today;
    notifyListeners();
  }

  void dismissEveningReminderBanner() {
    _dismissedEveningReminderDate = _today;
    notifyListeners();
  }

  String exportLocalDataJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'exportedAt': DateTime.now().toIso8601String(),
      'lang': _lang.name,
      'practiceSettings': {
        'dailyReminderEnabled': _dailyReminderEnabled,
        'dailyReminderTime': formattedDailyReminderTime,
        'eveningReflectionEnabled': _eveningReflectionEnabled,
        'eveningReflectionTime': formattedEveningReflectionTime,
        'journalPromptsEnabled': _journalPromptsEnabled,
      },
      'checkIns': _checkIns.map((c) => c.toJson()).toList(),
      'dailyReflections': _dailyReflections,
      'chatConversations':
          _chatConversations.map((c) => c.toJson()).toList(),
      'companionPersona': _companionPersona.toJson(),
    });
  }

  Future<void> clearLocalPracticeData() async {
    _checkIns.clear();
    _dailyReflections.clear();
    _chatConversations.clear();
    _companionPersona = const CompanionPersona();
    await _prefs?.remove(_checkInsStorageKey);
    await _prefs?.remove(_reflectionsStorageKey);
    await _prefs?.remove(_chatsStorageKey);
    await _prefs?.remove(_personaStorageKey);
    notifyListeners();
  }

  Future<void> learnFromCompanionTurn({
    required String userText,
    required CompanionEmotion emotion,
  }) async {
    _companionPersona = _companionPersona.evolve(
      userText: userText,
      emotion: emotion,
    );
    await _prefs?.setString(
      _personaStorageKey,
      jsonEncode(_companionPersona.toJson()),
    );
    notifyListeners();
  }

  Future<void> deleteChatConversation(String conversationId) async {
    _chatConversations.removeWhere((c) => c.id == conversationId);
    await _persistChatConversations();
    notifyListeners();

    if (isAuthenticated && _token != null) {
      try {
        await _api.deleteChatConversation(_token!, conversationId);
        _lastSyncedAt = DateTime.now();
        _lastSyncError = null;
        notifyListeners();
      } on ApiException catch (e) {
        _lastSyncError = e.message;
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _pushChatConversationToCloud(ChatConversation conv) async {
    try {
      await _api.upsertChatConversation(_token!, conv);
      _lastSyncedAt = DateTime.now();
      _lastSyncError = null;
      notifyListeners();
    } on ApiException catch (e) {
      _lastSyncError = e.message;
      notifyListeners();
    } catch (_) {}
  }

  void _sortChatConversations() {
    _chatConversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> _persistChatConversations() async {
    await _prefs?.setString(
      _chatsStorageKey,
      jsonEncode(_chatConversations.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> _persistCheckIns() async {
    await _prefs?.setString(
      _checkInsStorageKey,
      jsonEncode(_checkIns.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> _persistDailyReflections() async {
    await _prefs?.setString(
      _reflectionsStorageKey,
      jsonEncode(_dailyReflections),
    );
  }

  // ---- Friends & High-Score Aura ----

  Future<void> setAutoEncourageLowFriends(bool enabled) async {
    _autoEncourageLowFriends = enabled;
    await _prefs?.setBool(_kAutoEncourageLowFriends, enabled);
    notifyListeners();
  }

  Future<void> loadFriends() async {
    if (!isAuthenticated || _token == null) return;
    _friendsLoading = true;
    _friendsError = null;
    notifyListeners();
    try {
      // Ensure local avatar is backed up to MongoDB so friends see it.
      if (_avatarDataUrl.trim().isNotEmpty &&
          (_user?.avatar?.trim().isEmpty ?? true)) {
        await _reconcileAvatarWithServer();
      }
      final overview = await _api.fetchFriends(_token!, today: _today);
      _myFriendProfile = overview.myProfile;
      _friends
        ..clear()
        ..addAll(overview.friends);
      _incomingFriendRequests
        ..clear()
        ..addAll(overview.incomingRequests);
      _outgoingFriendRequests
        ..clear()
        ..addAll(overview.outgoingRequests);
      _friendEncouragements
        ..clear()
        ..addAll(overview.encouragements);
      _petGroups
        ..clear()
        ..addAll(overview.petGroups);
      _friendsLoading = false;
      notifyListeners();

      if (_friendLowEnergyAlertsEnabled) {
        _checkLowEnergyFriendNotifications();
      }
      if (_autoEncourageLowFriends) {
        await _autoSendComfortForLowEnergyFriends();
      }
    } on ApiException catch (e) {
      _friendsLoading = false;
      _friendsError = e.message;
      notifyListeners();
    } catch (e) {
      _friendsLoading = false;
      _friendsError = e.toString();
      notifyListeners();
    }
  }

  Future<void> _autoSendComfortForLowEnergyFriends() async {
    if (!isAuthenticated || _token == null) return;
    final sentNames = <String>[];
    for (final friend in _friends) {
      if (!friend.isLowEnergy) continue;
      final sessionKey = '${friend.id}_$_today';
      if (_autoEncouragedTodayKeys.contains(sessionKey)) continue;
      final alreadyInFeed = _friendEncouragements.any(
        (e) =>
            e.isMine &&
            e.isAuto &&
            e.recipientId == friend.id &&
            '${e.createdAt.year}-${e.createdAt.month.toString().padLeft(2, '0')}-${e.createdAt.day.toString().padLeft(2, '0')}' ==
                _today,
      );
      _autoEncouragedTodayKeys.add(sessionKey);
      if (alreadyInFeed) continue;

      try {
        final msg = buildLifeLovingEncouragement(
          friendUsername: friend.username,
          friendName: friend.name,
          friendFirstName: friend.firstName,
          kind: 'comfort',
          vi: _lang == Lang.vi,
          score: friend.displayScore,
        );
        final created = await _api.encourageFriend(
          _token!,
          friendUserId: friend.id,
          kind: 'comfort',
          message: msg,
          isAuto: true,
          today: _today,
        );
        if (created != null) {
          _friendEncouragements.insert(0, created);
          sentNames.add(friend.callName);
        }
      } catch (_) {}
    }
    if (sentNames.isNotEmpty) {
      _lastAutoEncouragedNames
        ..clear()
        ..addAll(sentNames);
      notifyListeners();
    }
  }

  static String buildLifeLovingEncouragement({
    required String friendName,
    String? friendUsername,
    String? friendFirstName,
    required String kind,
    required bool vi,
    int? score,
    int variant = 0,
  }) {
    final cleanUser = (friendUsername ?? '').trim();
    final cleanFirst = (friendFirstName ?? '').trim();
    final cleanFull = friendName.trim();
    // Cheer & comfort messages strictly show the user's Username (never full name when username is set)
    final callName = cleanUser.isNotEmpty
        ? cleanUser
        : (cleanFirst.isNotEmpty
            ? cleanFirst
            : (cleanFull.isNotEmpty ? cleanFull : (vi ? 'bạn' : 'friend')));
    final low = score != null && score > 0 && score < 200;

    if (!vi) {
      if (kind == 'comfort' || low) {
        final pool = [
          'Hey $callName, cloudy moments pass—take a deep calming breath and be gentle with yourself today. Every step forward shows how bright and resilient your spirit truly is!',
          'Sending you a warm hug, $callName! Life always holds quiet joys waiting around the corner, and I am right here cheering for your smile to return.',
        ];
        return pool[variant % pool.length];
      }
      final pool = [
        'Keep shining bright today, $callName! Your positive energy makes every day feel lighter and full of life!',
        'So proud of your energy today, $callName! Let’s keep enjoying the good moments and lifting each other up!',
      ];
      return pool[variant % pool.length];
    }

    if (kind == 'comfort' || low) {
      final pool = [
        '$callName ơi, hôm nay năng lượng hơi chùng xuống một chút cũng không sao đâu, hãy hít thở thật sâu và yêu thương bản thân nhẹ nhàng nhé. Mọi cơn mưa rồi sẽ tạnh và nắng ấm yêu đời luôn chờ bạn phía trước!',
        'Gửi $callName một cái ôm thật ấm áp! Dù hôm nay hơi mệt, cuộc sống vẫn còn rất nhiều điều dễ thương đang đợi bạn mỉm cười trở lại đấy!',
      ];
      return pool[variant % pool.length];
    }
    final pool = [
      'Tuyệt vời lắm $callName ơi, năng lượng tích cực hôm nay của bạn thật rạng rỡ! Cứ giữ nụ cười yêu đời và lan tỏa nguồn sáng ấm áp này nhé!',
      'Thật vui khi thấy $callName tràn đầy sức sống! Chúc bạn cả ngày thật nhiều niềm vui nhỏ xinh và bình an!',
    ];
    return pool[variant % pool.length];
  }

  Future<FriendEncouragement?> encourageFriend({
    required FriendProfile friend,
    required String kind,
    String? message,
  }) async {
    if (!isAuthenticated || _token == null) return null;
    final text = (message != null && message.trim().isNotEmpty)
        ? message.trim()
        : buildLifeLovingEncouragement(
            friendUsername: friend.username,
            friendName: friend.name,
            friendFirstName: friend.firstName,
            kind: kind,
            vi: _lang == Lang.vi,
            score: friend.displayScore,
            variant: DateTime.now().second,
          );
    final created = await _api.encourageFriend(
      _token!,
      friendUserId: friend.id,
      kind: kind,
      message: text,
      isAuto: false,
      today: _today,
    );
    if (created != null) {
      _friendEncouragements.insert(0, created);
      notifyListeners();
    }
    return created;
  }

  Future<PetNurtureResult?> nurtureSharedPet({
    required String friendUserId,
    String? petName,
    bool renameOnly = false,
  }) async {
    if (!isAuthenticated || _token == null) return null;
    final res = await _api.nurtureSharedPet(
      _token!,
      friendUserId: friendUserId,
      petName: petName,
      today: _today,
      renameOnly: renameOnly,
    );
    await loadFriends();
    return res;
  }

  Future<GroupEnergyPet?> createPetGroup({
    required List<String> memberUserIds,
    String? name,
    String? seedFriendUserId,
  }) async {
    if (!isAuthenticated || _token == null) return null;
    final created = await _api.createPetGroup(
      _token!,
      memberUserIds: memberUserIds,
      name: name,
      seedFriendUserId: seedFriendUserId,
      today: _today,
    );
    await loadFriends();
    return created;
  }

  Future<GroupEnergyPet?> addMembersToPetGroup({
    required String groupId,
    required List<String> memberUserIds,
  }) async {
    if (!isAuthenticated || _token == null) return null;
    final updated = await _api.addMembersToPetGroup(
      _token!,
      groupId: groupId,
      memberUserIds: memberUserIds,
      today: _today,
    );
    await loadFriends();
    return updated;
  }

  Future<GroupEnergyPet?> removeMemberFromPetGroup({
    required String groupId,
    required String memberId,
  }) async {
    if (!isAuthenticated || _token == null) return null;
    final updated = await _api.removeMemberFromPetGroup(
      _token!,
      groupId: groupId,
      memberId: memberId,
    );
    await loadFriends();
    return updated;
  }

  Future<PetNurtureResult?> nurturePetGroup({
    required String groupId,
    String? petName,
    bool renameOnly = false,
  }) async {
    if (!isAuthenticated || _token == null) return null;
    final res = await _api.nurturePetGroup(
      _token!,
      groupId: groupId,
      petName: petName,
      today: _today,
      renameOnly: renameOnly,
    );
    await loadFriends();
    return res;
  }

  Future<List<FriendProfile>> searchUsersForFriend(String query) async {
    if (!isAuthenticated || _token == null || query.trim().isEmpty) {
      return const [];
    }
    return _api.searchUsers(_token!, query: query.trim(), today: _today);
  }

  Future<String> sendFriendRequest({
    String? targetUserId,
    String? identifier,
  }) async {
    if (!isAuthenticated || _token == null) {
      throw const ApiException('Sign in required to add friends');
    }
    final status = await _api.sendFriendRequest(
      _token!,
      targetUserId: targetUserId,
      identifier: identifier,
    );
    await loadFriends();
    return status;
  }

  Future<void> respondToFriendRequest({
    required String friendshipId,
    required bool accept,
  }) async {
    if (!isAuthenticated || _token == null) return;
    await _api.respondFriendRequest(
      _token!,
      friendshipId: friendshipId,
      accept: accept,
    );
    await loadFriends();
  }

  Future<void> removeFriend(String friendUserId) async {
    if (!isAuthenticated || _token == null) return;
    await _api.removeFriend(_token!, friendUserId);
    await loadFriends();
  }

  // ---- Admin Management & Testing Dashboard ----

  Future<void> loadAdminOverview() async {
    if (!isAdmin || _token == null) return;
    _adminLoading = true;
    _adminError = null;
    notifyListeners();
    try {
      _adminOverview = await _api.fetchAdminOverview(_token!, today: _today);
      _adminLoading = false;
      notifyListeners();
    } on ApiException catch (e) {
      _adminLoading = false;
      _adminError = e.message;
      notifyListeners();
    } catch (e) {
      _adminLoading = false;
      _adminError = e.toString();
      notifyListeners();
    }
  }

  Future<void> adminUpdateUser(
    String userId, {
    String? role,
    bool? emailVerified,
    String? username,
    String? fullName,
  }) async {
    if (!isAdmin || _token == null) return;
    await _api.adminUpdateUser(
      _token!,
      userId,
      role: role,
      emailVerified: emailVerified,
      username: username,
      fullName: fullName,
    );
    await loadAdminOverview();
  }

  Future<void> adminDeleteUser(String userId) async {
    if (!isAdmin || _token == null) return;
    await _api.adminDeleteUser(_token!, userId);
    await loadAdminOverview();
  }

  Future<void> adminSetTestScore({
    String? userId,
    required int score,
  }) async {
    if (!isAdmin || _token == null) return;
    final targetId = (userId == null || userId.isEmpty) ? _user?.id : userId;
    final created = await _api.adminSetTestScore(
      _token!,
      userId: targetId,
      score: score,
      today: _today,
    );
    if (targetId == _user?.id && created != null) {
      _checkIns.removeWhere((c) => c.date == _today);
      _checkIns.add(created);
      await _persistCheckIns();
      notifyListeners();
    }
    await loadAdminOverview();
    if (_friends.isNotEmpty) {
      await loadFriends();
    }
  }

  Future<void> adminSeedDemoData() async {
    if (!isAdmin || _token == null) return;
    await _api.adminSeedDemo(_token!, today: _today);
    await loadAdminOverview();
    await loadFriends();
  }

  // ---------------------------------------------------------------------------
  // Mobile & Desktop Notifications (Warm Check-In Greetings + Low-Energy Friends)
  // ---------------------------------------------------------------------------

  Future<void> setDeviceNotificationsEnabled(bool enabled) async {
    _deviceNotificationsEnabled = enabled;
    await _prefs?.setBool(_kDeviceNotificationsEnabled, enabled);
    if (enabled && BrowserNotificationService.permissionStatus == 'default') {
      await BrowserNotificationService.requestPermission();
    }
    notifyListeners();
  }

  Future<void> setFriendLowEnergyAlertsEnabled(bool enabled) async {
    _friendLowEnergyAlertsEnabled = enabled;
    await _prefs?.setBool(_kFriendLowEnergyAlertsEnabled, enabled);
    notifyListeners();
  }

  Future<void> setTextScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.30).toDouble();
    if ((_textScale - clamped).abs() < 0.001) return;
    _textScale = clamped;
    await _prefs?.setDouble(_kTextScale, clamped);
    notifyListeners();
  }

  Future<String> syncDeviceNotificationPermission() async {
    final status = await BrowserNotificationService.syncPermission();
    notifyListeners();
    return status;
  }

  Future<String> requestDeviceNotificationPermission() async {
    final status = await BrowserNotificationService.requestPermission();
    notifyListeners();
    return status;
  }

  void dismissBannerNotification() {
    if (_activeBannerNotification == null) return;
    final currentId = _activeBannerNotification!.id;
    _activeBannerNotification = null;
    for (var i = 0; i < _notifications.length; i++) {
      if (_notifications[i].id == currentId) {
        _notifications[i] = _notifications[i].copyWith(read: true);
        break;
      }
    }
    notifyListeners();
  }

  void markAllNotificationsRead() {
    for (var i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].read) {
        _notifications[i] = _notifications[i].copyWith(read: true);
      }
    }
    notifyListeners();
  }

  String _timeSlotForHour(int hour) {
    if (hour >= 5 && hour < 12) return 'Morning';
    if (hour >= 12 && hour < 18) return 'Afternoon';
    if (hour >= 18 && hour < 22) return 'Evening';
    return 'Night';
  }

  AppNotificationItem? triggerGreetingCheckInNotification({
    bool force = false,
    DateTime? nowOverride,
    VoidCallback? onBrowserClick,
  }) {
    if (!force && (!_deviceNotificationsEnabled || !_dailyReminderEnabled)) {
      return null;
    }
    final now = nowOverride ?? DateTime.now();
    final slot = _timeSlotForHour(now.hour);
    final slotKey = '${_today}_$slot';
    if (!force && _lastGreetingSlotKey == slotKey) return null;

    // If user already checked in for this exact slot today, no need to nag unless forced
    final alreadyLoggedSlot = todayCheckIns.any((c) => c.timeOfDay == slot);
    if (!force && alreadyLoggedSlot) return null;

    _lastGreetingSlotKey = slotKey;
    unawaited(_prefs?.setString(_kLastGreetingSlotKey, slotKey));

    final vi = _lang == Lang.vi;
    final callName = (_user?.displayUsername.isNotEmpty == true)
        ? _user!.displayUsername
        : (vi ? 'bạn' : 'friend');

    late final String title;
    late final String body;
    if (vi) {
      switch (slot) {
        case 'Morning':
          title = 'Chào buổi sáng, $callName ☀️';
          body =
              'Sáng nay bạn thức dậy thấy trong người thế nào? Dành 30 giây ghi nhận năng lượng đầu ngày nhé!';
          break;
        case 'Afternoon':
          title = 'Chào buổi chiều, $callName 🌿';
          body =
              'Ngày hôm nay của bạn đang thế nào rồi? Ghé EnergyUp ghi lại cảm xúc hiện tại một chút nha!';
          break;
        case 'Evening':
          title = 'Chào buổi tối, $callName 🌇';
          body =
              'Hôm nay bạn thấy ra sao? Ghi nhận trạng thái buổi tối để lắng nghe cơ thể và cảm xúc của mình nhé.';
          break;
        default:
          title = 'Trước khi nghỉ ngơi, $callName 🌙';
          body =
              'Một ngày vừa qua với bạn thế nào? Ghi lại cảm xúc cuối ngày để thả lỏng và ngủ thật ngon nha!';
      }
    } else {
      switch (slot) {
        case 'Morning':
          title = 'Good morning, $callName ☀️';
          body =
              'How are you feeling as today begins? Take 30 seconds to check in with your energy.';
          break;
        case 'Afternoon':
          title = 'Good afternoon, $callName 🌿';
          body =
              'How is your day unfolding so far? Pause for a breath and log how you feel.';
          break;
        case 'Evening':
          title = 'Good evening, $callName 🌇';
          body =
              'How are you feeling this evening? Check in with your mood to reflect on today.';
          break;
        default:
          title = 'Winding down, $callName 🌙';
          body =
              'How did today feel for you? Record one gentle check-in before getting a restful sleep.';
      }
    }

    final item = AppNotificationItem(
      id: 'greet-${now.millisecondsSinceEpoch}',
      type: 'checkin_greeting',
      title: title,
      body: body,
      createdAt: now,
    );
    _notifications.insert(0, item);
    if (_notifications.length > 25) _notifications.removeLast();
    _activeBannerNotification = item;

    if (_deviceNotificationsEnabled) {
      BrowserNotificationService.showNotification(
        title: title,
        body: body,
        tag: 'energyup-greeting-$slotKey',
        onClick: onBrowserClick,
      );
    }
    notifyListeners();
    return item;
  }

  void _checkLowEnergyFriendNotifications({VoidCallback? onBrowserClick}) {
    if (!_friendLowEnergyAlertsEnabled) return;
    final vi = _lang == Lang.vi;
    AppNotificationItem? latestAlert;

    for (final friend in _friends) {
      if (!friend.isLowEnergy) continue;
      final key = '${friend.id}_$_today';
      if (_notifiedLowFriendKeys.contains(key)) continue;
      _notifiedLowFriendKeys.add(key);

      final handle = friend.callName;
      final score = friend.displayScore;
      final title = vi
          ? '💛 $handle đang có năng lượng thấp ($score)'
          : '💛 $handle has low energy ($score)';
      final body = vi
          ? 'Hôm nay $handle có vẻ hơi mệt hoặc trầm lắng. Ghé gửi một lời an ủi, cổ vũ giúp bạn ấy vui hơn nhé!'
          : '$handle seems to be having a heavy day. Tap to send a warm comforting message!';

      final item = AppNotificationItem(
        id: 'friend-low-${friend.id}-${DateTime.now().millisecondsSinceEpoch}',
        type: 'friend_low_energy',
        title: title,
        body: body,
        createdAt: DateTime.now(),
        friendUserId: friend.id,
        friendUsername: handle,
        friendScore: score,
      );
      _notifications.insert(0, item);
      if (_notifications.length > 25) _notifications.removeLast();
      latestAlert = item;

      if (_deviceNotificationsEnabled) {
        BrowserNotificationService.showNotification(
          title: title,
          body: body,
          tag: 'energyup-friend-$key',
          onClick: onBrowserClick,
        );
      }
    }

    if (latestAlert != null) {
      _activeBannerNotification = latestAlert;
      notifyListeners();
    }
  }

  AppNotificationItem triggerTestFriendLowNotification({
    VoidCallback? onBrowserClick,
  }) {
    final vi = _lang == Lang.vi;
    FriendProfile? lowFriend;
    for (final f in _friends) {
      if (f.isLowEnergy) {
        lowFriend = f;
        break;
      }
    }
    final handle = lowFriend?.callName ?? (vi ? 'minh_an' : 'alex_care');
    final score = lowFriend?.displayScore ?? 100;
    final title = vi
        ? '💛 $handle đang có năng lượng thấp ($score)'
        : '💛 $handle has low energy ($score)';
    final body = vi
        ? 'Hôm nay $handle có vẻ hơi mệt hoặc trầm lắng. Ghé gửi một lời an ủi, cổ vũ giúp bạn ấy vui hơn nhé!'
        : '$handle seems to be having a heavy day. Tap to send a warm comforting message!';

    final item = AppNotificationItem(
      id: 'friend-test-${DateTime.now().millisecondsSinceEpoch}',
      type: 'friend_low_energy',
      title: title,
      body: body,
      createdAt: DateTime.now(),
      friendUserId: lowFriend?.id,
      friendUsername: handle,
      friendScore: score,
    );
    _notifications.insert(0, item);
    if (_notifications.length > 25) _notifications.removeLast();
    _activeBannerNotification = item;

    if (_deviceNotificationsEnabled) {
      BrowserNotificationService.showNotification(
        title: title,
        body: body,
        tag: 'energyup-friend-test',
        onClick: onBrowserClick,
      );
    }
    notifyListeners();
    return item;
  }
}
