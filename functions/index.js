const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");

admin.initializeApp();

const geminiApiKey = defineSecret("GEMINI_API_KEY");

function requireAuth(request) {
  if (!request.auth || !request.auth.uid) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
}

async function callGeminiJson({ prompt, apiKey, model = "gemini-2.5-flash" }) {
  if (!apiKey) {
    throw new HttpsError(
      "failed-precondition",
      "GEMINI_API_KEY is not configured on the backend."
    );
  }

  const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`;

  const body = {
    contents: [{ role: "user", parts: [{ text: prompt }] }],
    generationConfig: {
      responseMimeType: "application/json",
      temperature: 0.3,
    },
  };

  let lastError = null;
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const resp = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(body),
      });

      if (!resp.ok) {
        const text = await resp.text();
        throw new Error(`Gemini HTTP ${resp.status}: ${text.slice(0, 200)}`);
      }

      const data = await resp.json();
      const rawText = data?.candidates?.[0]?.content?.parts?.[0]?.text;
      if (!rawText) {
        throw new Error("Empty response from Gemini.");
      }

      return JSON.parse(rawText);
    } catch (err) {
      lastError = err;
    }
  }

  throw new HttpsError(
    "internal",
    `AI generation failed after retry: ${lastError?.message || "Unknown error"}`
  );
}

exports.analyzeResume = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 60 },
  async (request) => {
    requireAuth(request);
    const { resumeText, targetRole, existingSkills = [] } = request.data || {};
    if (typeof resumeText !== "string" || resumeText.trim().length < 20) {
      throw new HttpsError("invalid-argument", "resumeText is too short.");
    }

    const prompt = `You are an engineering career mentor. Analyze the student's résumé text and return ONLY valid JSON matching this schema:
{
  "extractedSkills": ["string"],
  "experienceSummary": "string",
  "educationSummary": "string",
  "strengths": ["string"],
  "initialReadinessEstimate": 0
}
Rules:
- initialReadinessEstimate must be an integer 0..100 for target role "${targetRole || "Software Engineer"}".
- Combine/normalize technical skills found in the résumé and existing self-reported skills: ${JSON.stringify(existingSkills)}.
- Do not invent experience not present in the résumé.

Résumé text:
${resumeText.slice(0, 12000)}`;

    return callGeminiJson({
      prompt,
      apiKey: geminiApiKey.value() || process.env.GEMINI_API_KEY,
      model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
    });
  }
);

exports.analyzeSkillGaps = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 60 },
  async (request) => {
    requireAuth(request);
    const { extractedSkills = [], targetRole, year, branch } = request.data || {};
    if (!targetRole) {
      throw new HttpsError("invalid-argument", "targetRole is required.");
    }

    const prompt = `You are a technical career advisor. Compare the student's skills against the target role and return ONLY valid JSON matching this schema:
{
  "targetRole": "${targetRole}",
  "matchedSkills": ["string"],
  "missingSkills": [
    { "skill": "string", "priority": "high|medium|low", "reason": "string" }
  ],
  "readinessScore": 0,
  "scoreDisclaimer": "AI estimate, not an employer ATS score"
}
Student context: branch=${branch || "CS"}, year=${year || "3rd Year"}.
Student skills: ${JSON.stringify(extractedSkills)}
Rules:
- readinessScore must be 0..100.
- missingSkills must have 3 to 8 concrete, actionable technical skills.
- scoreDisclaimer must be exactly "AI estimate, not an employer ATS score".`;

    return callGeminiJson({
      prompt,
      apiKey: geminiApiKey.value() || process.env.GEMINI_API_KEY,
      model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
    });
  }
);

exports.generateStudyPlan = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 90 },
  async (request) => {
    requireAuth(request);
    const {
      targetRole,
      durationDays = 60,
      dailyStudyMinutes = 60,
      missingSkills = [],
    } = request.data || {};

    if (![30, 60, 90].includes(Number(durationDays))) {
      throw new HttpsError(
        "invalid-argument",
        "durationDays must be 30, 60, or 90."
      );
    }

    const prompt = `Create a practical ${durationDays}-day study roadmap for a student targeting "${targetRole}" with ${dailyStudyMinutes} minutes/day.
Missing skills to address: ${JSON.stringify(missingSkills)}
Return ONLY valid JSON:
{
  "durationDays": ${durationDays},
  "summary": "string",
  "tasks": [
    {
      "dayNumber": 1,
      "topic": "string",
      "title": "string",
      "description": "string",
      "estimatedMinutes": 30,
      "resourceTitle": "string",
      "resourceUrlOrQuery": "string"
    }
  ]
}
Rules:
- Generate 12 to 20 high-impact milestone tasks distributed across days 1..${durationDays}, starting with Day 1.
- estimatedMinutes must be between 15 and ${Math.max(45, Number(dailyStudyMinutes))}.
- For resourceUrlOrQuery, ONLY use official domains (docs.flutter.dev, developer.android.com, neetcode.io, leetcode.com, roadmap.sh, developer.mozilla.org, firebase.google.com, docs.python.org, react.dev) OR write a plain search query like "search: binary tree traversal practice". NEVER invent URLs.`;

    return callGeminiJson({
      prompt,
      apiKey: geminiApiKey.value() || process.env.GEMINI_API_KEY,
      model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
    });
  }
);

exports.generateTopicQuiz = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 60 },
  async (request) => {
    requireAuth(request);
    const { topic, targetRole } = request.data || {};
    if (!topic) {
      throw new HttpsError("invalid-argument", "topic is required.");
    }

    const prompt = `Generate a 5-question multiple-choice quiz on "${topic}" for a student preparing for "${targetRole || "Software Engineer"}".
Return ONLY valid JSON:
{
  "topic": "${topic}",
  "questions": [
    {
      "question": "string",
      "options": ["string", "string", "string", "string"],
      "correctIndex": 0,
      "explanation": "string"
    }
  ]
}
Rules:
- Exactly 5 questions.
- Each question must have exactly 4 distinct options.
- correctIndex must be 0, 1, 2, or 3.`;

    return callGeminiJson({
      prompt,
      apiKey: geminiApiKey.value() || process.env.GEMINI_API_KEY,
      model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
    });
  }
);

exports.evaluateQuiz = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 60 },
  async (request) => {
    requireAuth(request);
    const { topic, scorePercentage, missedQuestions = [] } = request.data || {};
    if (!topic || typeof scorePercentage !== "number") {
      throw new HttpsError(
        "invalid-argument",
        "topic and scorePercentage are required."
      );
    }

    const prompt = `A student scored ${scorePercentage}% on a "${topic}" quiz.
Missed questions: ${JSON.stringify(missedQuestions)}
Return ONLY valid JSON:
{
  "feedback": "string",
  "remedialTasks": [
    {
      "topic": "${topic}",
      "title": "string",
      "description": "string",
      "estimatedMinutes": 30,
      "resourceTitle": "string",
      "resourceUrlOrQuery": "string"
    }
  ]
}
Rules:
- If scorePercentage < 60, provide 2 focused remedialTasks; otherwise provide an empty array [].
- Never invent URLs; use vetted official domains or "search: <query>".`;

    return callGeminiJson({
      prompt,
      apiKey: geminiApiKey.value() || process.env.GEMINI_API_KEY,
      model: process.env.GEMINI_MODEL || "gemini-2.5-flash",
    });
  }
);
