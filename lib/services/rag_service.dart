import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class RagException implements Exception {
  final String message;
  const RagException(this.message);

  @override
  String toString() => message;
}

class RagSource {
  final int index;
  final String sourceId;
  final String title;
  final String publisher;
  final int year;
  final String topic;
  final String section;
  final String page;
  final String url;
  final String excerpt;
  final double score;

  const RagSource({
    required this.index,
    required this.sourceId,
    required this.title,
    required this.publisher,
    required this.year,
    required this.topic,
    required this.section,
    required this.page,
    required this.url,
    required this.excerpt,
    required this.score,
  });

  factory RagSource.fromJson(Map<String, dynamic> json) => RagSource(
        index: (json['index'] as num?)?.toInt() ?? 1,
        sourceId: (json['source_id'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        publisher: (json['publisher'] as String?) ?? '',
        year: (json['year'] as num?)?.toInt() ?? 0,
        topic: (json['topic'] as String?) ?? '',
        section: (json['section'] as String?) ?? '',
        page: (json['page'] as String?) ?? '',
        url: (json['url'] as String?) ?? '',
        excerpt: (json['excerpt'] as String?) ?? '',
        score: (json['score'] as num?)?.toDouble() ?? 0,
      );
}

class RagAnswer {
  final String status;
  final String lang;
  final String answer;
  final String voiceSummary;
  final String emote;
  final List<RagSource> sources;
  final String safetyNotice;
  final double latencyMs;
  final String mode;

  const RagAnswer({
    required this.status,
    required this.lang,
    required this.answer,
    this.voiceSummary = '',
    this.emote = 'idle',
    required this.sources,
    required this.safetyNotice,
    required this.latencyMs,
    required this.mode,
  });

  factory RagAnswer.fromJson(Map<String, dynamic> json) => RagAnswer(
        status: (json['status'] as String?) ?? 'abstained',
        lang: (json['lang'] as String?) ?? 'vi',
        answer: (json['answer'] as String?) ?? '',
        voiceSummary: (json['voice_summary'] as String?) ?? '',
        emote: (json['emote'] as String?) ?? 'idle',
        sources: ((json['sources'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RagSource.fromJson)
            .toList(),
        safetyNotice: (json['safety_notice'] as String?) ?? '',
        latencyMs: (json['latency_ms'] as num?)?.toDouble() ?? 0,
        mode: (json['mode'] as String?) ?? '',
      );
}

class SymptomCategory {
  final String id;
  final String label;

  const SymptomCategory({required this.id, required this.label});

  factory SymptomCategory.fromJson(Map<String, dynamic> json) =>
      SymptomCategory(
        id: (json['id'] as String?) ?? '',
        label: (json['label'] as String?) ?? '',
      );
}

class SymptomItem {
  final String id;
  final String category;
  final String label;
  final bool redFlag;

  const SymptomItem({
    required this.id,
    required this.category,
    required this.label,
    required this.redFlag,
  });

  factory SymptomItem.fromJson(Map<String, dynamic> json) => SymptomItem(
        id: (json['id'] as String?) ?? '',
        category: (json['category'] as String?) ?? '',
        label: (json['label'] as String?) ?? '',
        redFlag: (json['red_flag'] as bool?) ?? false,
      );
}

class SymptomCatalog {
  final String lang;
  final List<SymptomCategory> categories;
  final List<SymptomItem> symptoms;
  final int conditionCount;

  const SymptomCatalog({
    required this.lang,
    required this.categories,
    required this.symptoms,
    required this.conditionCount,
  });

  factory SymptomCatalog.fromJson(Map<String, dynamic> json) => SymptomCatalog(
        lang: (json['lang'] as String?) ?? 'vi',
        categories: ((json['categories'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SymptomCategory.fromJson)
            .toList(),
        symptoms: ((json['symptoms'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SymptomItem.fromJson)
            .toList(),
        conditionCount: (json['condition_count'] as num?)?.toInt() ?? 0,
      );
}

class ConditionAssessment {
  final String id;
  final String name;
  final String baseRate;
  final String likelihoodBand;
  final String likelihoodLabel;
  final List<String> matchedSymptoms;
  final String summary;
  final String selfCare;
  final String whenToSeeDoctor;

  const ConditionAssessment({
    required this.id,
    required this.name,
    required this.baseRate,
    required this.likelihoodBand,
    required this.likelihoodLabel,
    required this.matchedSymptoms,
    required this.summary,
    required this.selfCare,
    required this.whenToSeeDoctor,
  });

  factory ConditionAssessment.fromJson(Map<String, dynamic> json) =>
      ConditionAssessment(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        baseRate: (json['base_rate'] as String?) ?? '',
        likelihoodBand: (json['likelihood_band'] as String?) ?? 'moderate',
        likelihoodLabel: (json['likelihood_label'] as String?) ?? '',
        matchedSymptoms: ((json['matched_symptoms'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        summary: (json['summary'] as String?) ?? '',
        selfCare: (json['self_care'] as String?) ?? '',
        whenToSeeDoctor: (json['when_to_see_doctor'] as String?) ?? '',
      );
}

class SymptomAssessmentResult {
  final String status;
  final String lang;
  final String urgency;
  final String urgencyLabel;
  final String urgencyAdvice;
  final List<String> detectedSymptoms;
  final List<String> redFlags;
  final String objectiveNote;
  final String disclaimer;
  final List<ConditionAssessment> assessments;
  final String voiceSummary;
  final double latencyMs;

  const SymptomAssessmentResult({
    required this.status,
    required this.lang,
    required this.urgency,
    required this.urgencyLabel,
    required this.urgencyAdvice,
    required this.detectedSymptoms,
    required this.redFlags,
    required this.objectiveNote,
    required this.disclaimer,
    required this.assessments,
    required this.voiceSummary,
    required this.latencyMs,
  });

  factory SymptomAssessmentResult.fromJson(Map<String, dynamic> json) =>
      SymptomAssessmentResult(
        status: (json['status'] as String?) ?? 'assessed',
        lang: (json['lang'] as String?) ?? 'vi',
        urgency: (json['urgency'] as String?) ?? 'self_care',
        urgencyLabel: (json['urgency_label'] as String?) ?? '',
        urgencyAdvice: (json['urgency_advice'] as String?) ?? '',
        detectedSymptoms:
            ((json['detected_symptoms'] as List<dynamic>?) ?? const [])
                .map((e) => e.toString())
                .toList(),
        redFlags: ((json['red_flags'] as List<dynamic>?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        objectiveNote: (json['objective_note'] as String?) ?? '',
        disclaimer: (json['disclaimer'] as String?) ?? '',
        assessments: ((json['assessments'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ConditionAssessment.fromJson)
            .toList(),
        voiceSummary: (json['voice_summary'] as String?) ?? '',
        latencyMs: (json['latency_ms'] as num?)?.toDouble() ?? 0,
      );
}

/// REST client for the bilingual (VI/EN) Health AI Companion RAG & Symptom API.
class RagService {
  static const _timeout = Duration(seconds: 30);
  final String baseUrl;
  final http.Client _client;

  RagService({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  Future<bool> checkHealth() async {
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return false;
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      return body is Map<String, dynamic> && body['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> fetchLlmModel() async {
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      if (body is Map<String, dynamic> && body['ok'] == true) {
        final llm = body['llm'];
        if (llm is Map && llm['ready'] == true) {
          final m = (llm['model'] ?? '').toString().trim();
          return m.isNotEmpty ? m : null;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<RagAnswer> ask(
    String question, {
    int topK = 3,
    String lang = 'vi',
    String doctorName = '',
    bool concise = false,
    List<Map<String, String>> history = const [],
    String memorySummary = '',
    String personaProfile = '',
  }) async {
    http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$baseUrl/api/rag/ask'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'question': question,
              'top_k': topK,
              'lang': lang,
              'doctor_name': doctorName,
              'concise': concise,
              'history': history,
              if (memorySummary.isNotEmpty) 'memory_summary': memorySummary,
              if (personaProfile.isNotEmpty) 'persona_profile': personaProfile,
            }),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw RagException(
        lang == 'en'
            ? 'Connection to RAG server timed out. Please try again.'
            : 'Hết thời gian kết nối tới máy chủ RAG. Vui lòng thử lại.',
      );
    } catch (_) {
      throw RagException(
        lang == 'en'
            ? 'Unable to reach Health AI server ($baseUrl).'
            : 'Không kết nối được tới máy chủ Health AI ($baseUrl).',
      );
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw RagException('Health AI server error (${res.statusCode}).');
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const RagException('Invalid server response.');
    }
    return RagAnswer.fromJson(decoded);
  }

  /// Calls the public HTTPS Cloud Companion AI endpoint (Netlify Function +
  /// Netlify AI Gateway) when the local FastAPI backend is not reachable.
  Future<RagAnswer> askCloudCompanion(
    String endpointUrl,
    String question, {
    String lang = 'vi',
    String doctorName = '',
    bool concise = true,
    List<Map<String, String>> history = const [],
    String memorySummary = '',
    String personaProfile = '',
  }) async {
    http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse(endpointUrl),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'question': question,
              'lang': lang,
              'doctor_name': doctorName,
              'concise': concise,
              'history': history,
              if (memorySummary.isNotEmpty) 'memory_summary': memorySummary,
              if (personaProfile.isNotEmpty) 'persona_profile': personaProfile,
            }),
          )
          .timeout(const Duration(seconds: 22));
    } catch (_) {
      throw const RagException('cloud_companion_unavailable');
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw RagException('cloud_companion_http_${res.statusCode}');
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const RagException('cloud_companion_invalid_json');
    }
    final parsed = RagAnswer.fromJson(decoded);
    if (parsed.answer.trim().isEmpty) {
      throw const RagException('cloud_companion_empty');
    }
    return parsed;
  }

  Future<SymptomCatalog> fetchSymptomCatalog({String lang = 'vi'}) async {
    http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$baseUrl/api/symptoms/catalog?lang=$lang'))
          .timeout(_timeout);
    } catch (_) {
      throw RagException(
        lang == 'en'
            ? 'Unable to load symptom catalog ($baseUrl).'
            : 'Không tải được danh mục triệu chứng ($baseUrl).',
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw RagException('Symptom catalog error (${res.statusCode}).');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const RagException('Invalid catalog response.');
    }
    return SymptomCatalog.fromJson(decoded);
  }

  Future<SymptomAssessmentResult> assessSymptoms({
    required List<String> symptomIds,
    String freeText = '',
    String duration = 'acute_1_3d',
    String lang = 'vi',
  }) async {
    http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$baseUrl/api/symptoms/assess'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'symptom_ids': symptomIds,
              'free_text': freeText,
              'duration': duration,
              'lang': lang,
            }),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw RagException(
        lang == 'en'
            ? 'Symptom assessment timed out. Please try again.'
            : 'Hết thời gian đánh giá triệu chứng. Vui lòng thử lại.',
      );
    } catch (_) {
      throw RagException(
        lang == 'en'
            ? 'Unable to reach Health AI server ($baseUrl).'
            : 'Không kết nối được tới máy chủ Health AI ($baseUrl).',
      );
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw RagException('Symptom assessment error (${res.statusCode}).');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const RagException('Invalid assessment response.');
    }
    return SymptomAssessmentResult.fromJson(decoded);
  }
}
