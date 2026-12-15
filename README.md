# Regain AI

An Android-first Flutter app for students that turns a résumé into an adaptive study loop:
**Résumé Upload → Skill-Gap Analysis → AI Study Roadmap → Focus Sessions → Topic Quizzes → Adaptive Roadmap & Readiness Score Updates.**

## Architecture
- **Flutter + Material 3** (dark-first theme with emerald accent, Riverpod, GoRouter, feature-first layout under `lib/features/` and `lib/core/`).
- **Firebase**: Auth (Email/Password + Google Sign-In), Cloud Firestore (`users/{uid}/...`), Firebase Storage (`users/{uid}/resumes/`), Cloud Functions (`functions/index.js`) as the Gemini AI proxy.
- **No API keys in Flutter**: Gemini calls run strictly through the backend proxy (`functions/index.js`). Every AI JSON response is validated against [`docs/ai_schemas.md`](docs/ai_schemas.md) in [`lib/core/ai/ai_validators.dart`](lib/core/ai/ai_validators.dart) with automatic 1x retry on invalid output.

## Firebase & Blaze Plan Note
- Deploying Firebase Cloud Functions (`functions/index.js`) and Cloud Storage in production requires the **Firebase Blaze (pay-as-you-go)** plan (with generous free-tier monthly quotas).
- **Cheapest compliant alternative if Blaze is not enabled**: Host `functions/index.js` as a lightweight HTTPS service on **Cloud Run / Render / Fly.io free tier** verifying the Firebase ID token (`admin.auth().verifyIdToken(...)`) with `GEMINI_API_KEY` stored in server environment variables. Never embed `GEMINI_API_KEY` in the Flutter client.

## Setup

### 1. Flutter & Firebase Config
1. Create or select a Firebase project in the Firebase Console.
2. Enable **Authentication** (Email/Password and Google Sign-In), **Cloud Firestore**, and **Firebase Storage**.
3. Download `google-services.json` for Android package `com.regainai.regain_ai` and place it at `android/app/google-services.json`.
4. Deploy security rules:
   ```bash
   firebase deploy --only firestore:rules,storage
   ```

### 2. AI Backend Configuration (Cloud Functions)
1. Copy `.env.example` to `functions/.env` for local emulator testing, or set the production secret:
   ```bash
   cd functions && npm install
   firebase functions:secrets:set GEMINI_API_KEY
   firebase deploy --only functions
   ```

### 3. Local Testing with Firebase Emulators
```bash
firebase emulators:start
flutter run --dart-define=USE_FIREBASE_EMULATOR=true
```
(Default emulator host for Android emulator is `10.0.2.2`.)

## Android Permissions
- `android.permission.INTERNET` (standard network access for Firebase & AI proxy).
- No invasive or Play-Store-restricted permissions (such as `PACKAGE_USAGE_STATS` or `SYSTEM_ALERT_WINDOW`) are requested in the MVP build.

## Build & Test
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Demo Flow (Acceptance Test)
1. Sign up and complete student onboarding.
2. Open **Career** and upload a sample text-based PDF résumé.
3. Review extracted skills, skill gaps, and readiness score (`AI estimate, not an employer ATS score`).
4. Open **Planner** and generate a **60-day** roadmap.
5. Open a task and tap **Focus** to start a focus session.
6. Complete the session; verify it appears in Focus history & Home analytics.
7. Tap **Quiz** for that topic and deliberately score `< 60%`.
8. Verify the weak topic is flagged, remedial tasks are inserted into the roadmap, and the readiness score updates.
9. Kill and reopen the app; all state persists in Firestore.
