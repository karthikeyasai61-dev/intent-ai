# Regain AI — AI Response JSON Schemas

All AI calls go through the Firebase Cloud Functions proxy (`functions/index.js`) using Gemini with `responseMimeType: "application/json"`. Every response is validated on both the backend and the Flutter client (`lib/core/ai/ai_validators.dart`) before being persisted to Firestore. On invalid output, the client/proxy retries once, then surfaces a clear error.

## 1. Résumé Analysis (`analyzeResume`)
```json
{
  "extractedSkills": ["Dart", "Flutter", "SQL", "Git"],
  "experienceSummary": "1 internship building mobile UIs...",
  "educationSummary": "B.Tech CSE, 3rd Year",
  "strengths": ["Strong UI fundamentals", "Hands-on project experience"],
  "initialReadinessEstimate": 58
}
```
Constraints:
- `extractedSkills`: non-empty `string[]` (at least 1 item)
- `experienceSummary`, `educationSummary`: non-empty `string`
- `strengths`: `string[]`
- `initialReadinessEstimate`: `number` in `0..100`

## 2. Skill-Gap Analysis (`analyzeSkillGaps`)
```json
{
  "targetRole": "Software Engineer Intern",
  "matchedSkills": ["Git", "SQL"],
  "missingSkills": [
    {
      "skill": "Data Structures & Algorithms",
      "priority": "high",
      "reason": "Core requirement for technical interviews"
    }
  ],
  "readinessScore": 54,
  "scoreDisclaimer": "AI estimate, not an employer ATS score"
}
```
Constraints:
- `targetRole`: non-empty `string`
- `matchedSkills`: `string[]`
- `missingSkills`: `Array<{ skill: string, priority: "high" | "medium" | "low", reason: string }>` (non-empty)
- `readinessScore`: `number` in `0..100`
- `scoreDisclaimer`: `"AI estimate, not an employer ATS score"`

## 3. Study Plan Generation (`generateStudyPlan`)
```json
{
  "durationDays": 60,
  "summary": "60-day structured roadmap focusing on DSA, System Design, and Backend APIs.",
  "tasks": [
    {
      "dayNumber": 1,
      "topic": "Arrays & Hashing",
      "title": "Solve 3 two-pointer & hash-map problems",
      "description": "Practice frequency counting and sliding window patterns.",
      "estimatedMinutes": 45,
      "resourceTitle": "NeetCode Arrays & Hashing",
      "resourceUrlOrQuery": "https://neetcode.io/roadmap"
    }
  ]
}
```
Constraints:
- `durationDays`: `30 | 60 | 90`
- `summary`: non-empty `string`
- `tasks`: non-empty array of tasks
- `dayNumber`: `1..durationDays`
- `estimatedMinutes`: `10..240`
- `resourceUrlOrQuery`: either a vetted official domain URL (`https://developer.android.com/...`, `https://docs.flutter.dev/...`, `https://neetcode.io/...`, `https://leetcode.com/...`, `https://roadmap.sh/...`, `https://developer.mozilla.org/...`, `https://firebase.google.com/...`, `https://docs.python.org/...`, `https://reactjs.org/...`, `https://react.dev/...`, `https://geeksforgeeks.org/...`) OR a plain search query string (never an invented URL).

## 4. Quiz Generation (`generateTopicQuiz`)
```json
{
  "topic": "Arrays & Hashing",
  "questions": [
    {
      "question": "What is the average time complexity of a hash table lookup?",
      "options": ["O(1)", "O(log n)", "O(n)", "O(n log n)"],
      "correctIndex": 0,
      "explanation": "Hash tables provide constant-time average lookup."
    }
  ]
}
```
Constraints:
- `topic`: non-empty `string`
- `questions`: **exactly 5** items
- `options`: **exactly 4** non-empty strings
- `correctIndex`: integer `0..3`
- `explanation`: non-empty `string`

## 5. Quiz Evaluation & Remedial Suggestion (`evaluateQuiz`)
Scoring is computed deterministically (`correctCount / 5 * 100`), and if `scorePercentage < 60`, the adaptive loop generates 2 remedial tasks:
```json
{
  "feedback": "Review hash collisions and two-pointer invariants before retrying.",
  "remedialTasks": [
    {
      "topic": "Arrays & Hashing",
      "title": "Remedial: Hash Map Fundamentals",
      "description": "Revisit collision handling and solve 2 easy hash map problems.",
      "estimatedMinutes": 30,
      "resourceTitle": "Search: hash map fundamentals practice",
      "resourceUrlOrQuery": "search: hash map fundamentals practice problems"
    }
  ]
}
```
