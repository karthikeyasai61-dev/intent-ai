import 'package:cloud_functions/cloud_functions.dart';
import 'package:regain_ai/core/ai/ai_validators.dart';
import 'package:regain_ai/features/career/domain/skill_gap_analysis.dart';
import 'package:regain_ai/features/planner/domain/quiz_models.dart';

class AiServiceException implements Exception {
  AiServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Client for the Firebase Cloud Functions AI proxy.
/// Validates every AI JSON response against `docs/ai_schemas.md`, retries once
/// on invalid output, and never saves or returns unvalidated data.
class AiService {
  AiService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<T> _callAndValidate<T>({
    required String functionName,
    required Map<String, dynamic> payload,
    required T Function(Map<String, dynamic> json) validator,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final callable = _functions.httpsCallable(functionName);
        final result = await callable.call<dynamic>(payload);
        final data = result.data;
        if (data is! Map) {
          throw AiValidationException('AI response was not a JSON object');
        }
        return validator(Map<String, dynamic>.from(data));
      } on FirebaseFunctionsException catch (e) {
        if (e.code == 'failed-precondition' || e.code == 'unauthenticated') {
          throw AiServiceException(
            e.message ?? 'AI backend is not configured (${e.code}).',
          );
        }
        lastError = e;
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
