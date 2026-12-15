enum SkillGapPriority { high, medium, low }

class MissingSkill {
  const MissingSkill({
    required this.skill,
    required this.priority,
    required this.reason,
  });

  final String skill;
  final SkillGapPriority priority;
  final String reason;

  factory MissingSkill.fromMap(Map<String, dynamic> map) {
    final rawPriority = (map['priority'] as String? ?? 'medium').toLowerCase();
    final priority = switch (rawPriority) {
      'high' => SkillGapPriority.high,
      'low' => SkillGapPriority.low,
      _ => SkillGapPriority.medium,
    };
    return MissingSkill(
      skill: map['skill'] as String,
      priority: priority,
      reason: map['reason'] as String,
    );
  }

  Map<String, dynamic> toMap() => {
        'skill': skill,
        'priority': priority.name,
        'reason': reason,
      };
}

class SkillGapAnalysis {
  const SkillGapAnalysis({
    required this.targetRole,
    required this.matchedSkills,
    required this.missingSkills,
    required this.readinessScore,
    required this.scoreDisclaimer,
  });

  static const String defaultDisclaimer =
      'AI estimate, not an employer ATS score';

  final String targetRole;
  final List<String> matchedSkills;
  final List<MissingSkill> missingSkills;
  final double readinessScore;
  final String scoreDisclaimer;

  factory SkillGapAnalysis.fromMap(Map<String, dynamic> map) {
    return SkillGapAnalysis(
      targetRole: (map['targetRole'] as String?) ?? '',
      matchedSkills: (map['matchedSkills'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      missingSkills: (map['missingSkills'] as List<dynamic>?)
              ?.map((e) => MissingSkill.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          const [],
      readinessScore: (map['readinessScore'] as num?)?.toDouble() ?? 0,
      scoreDisclaimer:
          (map['scoreDisclaimer'] as String?) ?? defaultDisclaimer,
    );
  }

  Map<String, dynamic> toMap() => {
        'targetRole': targetRole,
        'matchedSkills': matchedSkills,
        'missingSkills': missingSkills.map((e) => e.toMap()).toList(),
        'readinessScore': readinessScore,
        'scoreDisclaimer': scoreDisclaimer,
      };
}
