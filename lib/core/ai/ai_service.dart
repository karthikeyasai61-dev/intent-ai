import 'dart:convert';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:regain_ai/core/ai/ai_validators.dart';
import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';
import 'package:regain_ai/features/planner/domain/quiz_models.dart';

class AiServiceException implements Exception {
  AiServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for the AI backend proxy.
/// Supports either a free-tier Render HTTPS proxy (`--dart-define=AI_PROXY_URL=...`)
/// or Firebase Cloud Functions when `AI_PROXY_URL` is empty.
/// Validates every AI JSON response against `docs/ai_schemas.md`, retries once
/// on invalid output, and never saves or returns unvalidated data.
class AiService {
  AiService({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    http.Client? httpClient,
    String? proxyBaseUrl,
  })  : _functions = functions ?? FirebaseFunctions.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _http = httpClient ?? http.Client(),
        _proxyBaseUrl = proxyBaseUrl ??
            const String.fromEnvironment('AI_PROXY_URL', defaultValue: '');

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  final http.Client _http;
  final String _proxyBaseUrl;

  Future<Map<String, dynamic>> _invokeRaw(
    String functionName,
    Map<String, dynamic> payload,
  ) async {
    if (_proxyBaseUrl.isNotEmpty) {
      final user = _auth.currentUser;
      if (user == null) {
        throw AiServiceException('Sign in is required for AI features.');
      }
      final idToken = await user.getIdToken();
      final base = _proxyBaseUrl.endsWith('/')
          ? _proxyBaseUrl.substring(0, _proxyBaseUrl.length - 1)
          : _proxyBaseUrl;
      final uri = Uri.parse('$base/$functionName');
      final response = await _http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 60));

      final decoded = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final msg = (decoded is Map && decoded['error'] != null)
            ? decoded['error'].toString()
            : 'HTTP ${response.statusCode}';
        if (response.statusCode == 401 || response.statusCode == 503) {
          throw AiServiceException(msg);
        }
        throw AiValidationException(msg);
      }
      if (decoded is! Map) {
        throw AiValidationException('AI response was not a JSON object');
      }
      return Map<String, dynamic>.from(decoded);
    }

    final callable = _functions.httpsCallable(functionName);
    final result = await callable.call<dynamic>(payload);
    final data = result.data;
    if (data is! Map) {
      throw AiValidationException('AI response was not a JSON object');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<T> _callAndValidate<T>({
    required String functionName,
    required Map<String, dynamic> payload,
    required T Function(Map<String, dynamic> json) validator,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final data = await _invokeRaw(functionName, payload);
        return validator(data);
      } on FirebaseFunctionsException catch (e) {
        if (e.code == 'failed-precondition' || e.code == 'unauthenticated') {
          throw AiServiceException(
            e.message ?? 'AI backend is not configured (${e.code}).',
          );
        }
        lastError = e;
      } on AiServiceException {
        rethrow;
      } on AiValidationException catch (e) {
        lastError = e;
      } catch (e) {
        lastError = e;
      }
    }

    throw AiServiceException(
      'AI request "$functionName" failed after retry: $lastError',
    );
  }

  Future<ValidatedResumeAnalysis> analyzeResume({
    required String resumeText,
    required String targetRole,
    required List<String> existingSkills,
  }) {
    return _callAndValidate(
      functionName: 'analyzeResume',
      payload: {
        'resumeText': resumeText,
        'targetRole': targetRole,
        'existingSkills': existingSkills,
      },
      validator: AiValidators.validateResumeAnalysis,
    );
  }

  Future<SkillGapAnalysis> analyzeSkillGaps({
    required List<String> extractedSkills,
    required String targetRole,
    required String year,
    required String branch,
  }) {
    return _callAndValidate(
      functionName: 'analyzeSkillGaps',
      payload: {
        'extractedSkills': extractedSkills,
        'targetRole': targetRole,
        'year': year,
        'branch': branch,
      },
      validator: AiValidators.validateSkillGapAnalysis,
    );
  }

  Future<ValidatedStudyPlanPayload> generateStudyPlan({
    required String targetRole,
    required int durationDays,
    required int dailyStudyMinutes,
    required List<MissingSkill> missingSkills,
  }) {
    return _callAndValidate(
      functionName: 'generateStudyPlan',
      payload: {
        'targetRole': targetRole,
        'durationDays': durationDays,
        'dailyStudyMinutes': dailyStudyMinutes,
        'missingSkills': missingSkills.map((e) => e.toMap()).toList(),
      },
      validator: AiValidators.validateStudyPlan,
    );
  }

  Future<GeneratedQuiz> generateTopicQuiz({
    required String topic,
    required String targetRole,
  }) {
    return _callAndValidate(
      functionName: 'generateTopicQuiz',
      payload: {
        'topic': topic,
        'targetRole': targetRole,
      },
      validator: AiValidators.validateQuiz,
    );
  }

  Future<ValidatedQuizEvaluation> evaluateQuiz({
    required String topic,
    required double scorePercentage,
    required List<String> missedQuestions,
    required int targetDayNumber,
  }) {
    return _callAndValidate(
      functionName: 'evaluateQuiz',
      payload: {
        'topic': topic,
        'scorePercentage': scorePercentage,
        'missedQuestions': missedQuestions,
      },
      validator: (json) => AiValidators.validateQuizEvaluation(
        json,
        targetDayNumber: targetDayNumber,
      ),
    );
  }
}
