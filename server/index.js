const express = require("express");
const cors = require("cors");
const admin = require("firebase-admin");

// Initialize firebase-admin using projectId (sufficient for verifying ID tokens via Google public keys)
const projectId = process.env.FIREBASE_PROJECT_ID || "projectx-6f6f2";
if (!admin.apps.length) {
  admin.initializeApp({ projectId });
}

const app = express();
app.use(cors());
app.use(express.json({ limit: "2mb" }));

const GEMINI_API_KEY = process.env.GEMINI_API_KEY;
const GEMINI_MODEL = process.env.GEMINI_MODEL || "gemini-2.5-flash";

async function requireFirebaseAuth(req, res, next) {
  const authHeader = req.headers.authorization || "";
  if (!authHeader.startsWith("Bearer ")) {
    return res.status(401).json({ error: "Missing Authorization Bearer token." });
  }
  const idToken = authHeader.slice(7).trim();
  try {
    const decoded = await admin.auth().verifyIdToken(idToken);
    req.uid = decoded.uid;
    return next();
  } catch (err) {
    return res.status(401).json({ error: "Invalid Firebase ID token." });
  }
}

async function callGeminiJson(prompt) {
  if (!GEMINI_API_KEY) {
    const err = new Error("GEMINI_API_KEY is not configured on the server.");
    err.statusCode = 503;
    throw err;
  }

  const url = `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent?key=${encodeURIComponent(GEMINI_API_KEY)}`;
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

  const error = new Error(
    `AI generation failed after retry: ${lastError?.message || "Unknown error"}`
  );
  error.statusCode = 502;
  throw error;
}

app.get("/health", (_req, res) => {
  res.json({ ok: true, service: "regain-ai-proxy", projectId });
});

app.post("/analyzeResume", requireFirebaseAuth, async (req, res) => {
  try {
    const { resumeText, targetRole, existingSkills = [] } = req.body || {};
    if (typeof resumeText !== "string" || resumeText.trim().length < 20) {
      return res.status(400).json({ error: "resumeText is too short." });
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

    const json = await callGeminiJson(prompt);
    return res.json(json);
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post("/analyzeSkillGaps", requireFirebaseAuth, async (req, res) => {
  try {
    const { extractedSkills = [], targetRole, year, branch } = req.body || {};
    if (!targetRole) {
      return res.status(400).json({ error: "targetRole is required." });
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

    const json = await callGeminiJson(prompt);
    return res.json(json);
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post("/generateStudyPlan", requireFirebaseAuth, async (req, res) => {
  try {
    const {
      targetRole,
      durationDays = 60,
      dailyStudyMinutes = 60,
      missingSkills = [],
    } = req.body || {};
    if (![30, 60, 90].includes(Number(durationDays))) {
      return res
        .status(400)
        .json({ error: "durationDays must be 30, 60, or 90." });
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

    const json = await callGeminiJson(prompt);
    return res.json(json);
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post("/generateTopicQuiz", requireFirebaseAuth, async (req, res) => {
  try {
    const { topic, targetRole } = req.body || {};
    if (!topic) {
      return res.status(400).json({ error: "topic is required." });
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

    const json = await callGeminiJson(prompt);
    return res.json(json);
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

app.post("/evaluateQuiz", requireFirebaseAuth, async (req, res) => {
  try {
    const { topic, scorePercentage, missedQuestions = [] } = req.body || {};
    if (!topic || typeof scorePercentage !== "number") {
      return res
        .status(400)
        .json({ error: "topic and scorePercentage are required." });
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

    const json = await callGeminiJson(prompt);
    return res.json(json);
  } catch (err) {
    return res.status(err.statusCode || 500).json({ error: err.message });
  }
});

const port = Number(process.env.PORT || 8080);
app.listen(port, () => {
  console.log(`Regain AI proxy listening on port ${port}`);
});
