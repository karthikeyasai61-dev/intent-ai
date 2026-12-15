# Regain AI — Known Limitations & Cut Scope

## 1. Live Firebase Credentials Required for End-to-End Execution
- `android/app/google-services.json` and a deployed `GEMINI_API_KEY` secret in Firebase Cloud Functions are not committed to the repository.
- Without `google-services.json`, the app intentionally displays `FirebaseConfigRequiredScreen` rather than faking data or bypassing authentication.

## 2. Stretch Features Deferred (Priority Cut from Bottom)
Per the hackathon priority order (MVP end-to-end loop > Focus UI > reliability > stretch):
- **Usage tracking (`UsageStatsManager`) & App blocking (`BlockingService`)**: Deferred. Android `UsageStatsManager` only reads foreground usage stats and cannot block apps on its own; reliable blocking requires AccessibilityService or Device Admin/Family Link APIs with strict Play Store policy review.
- **Improved résumé PDF export**: Deferred.
- **FCM push reminders**: Deferred.
- **Telugu / Hindi localization & voice input**: Deferred.

## 3. PDF Extraction Scope
- `syncfusion_flutter_pdf` extracts text from standard text-based PDFs. Scanned image-only PDFs without embedded text will return a clear validation error asking for a text-based PDF.
