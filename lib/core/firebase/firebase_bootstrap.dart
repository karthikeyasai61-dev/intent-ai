import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:regain_ai/core/theme/app_tokens.dart';
import 'package:regain_ai/core/widgets/app_card.dart';

/// Result of attempting to initialize Firebase at app startup.
class FirebaseBootstrapResult {
  const FirebaseBootstrapResult({
    required this.isReady,
    this.errorMessage,
    this.usingEmulator = false,
  });

  final bool isReady;
  final String? errorMessage;
  final bool usingEmulator;
}

/// Initializes Firebase and optionally connects to the local Firebase Emulator
/// Suite when `--dart-define=USE_FIREBASE_EMULATOR=true` is passed.
Future<FirebaseBootstrapResult> bootstrapFirebase() async {
  const useEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: false,
  );
  const useFunctionsEmulator = bool.fromEnvironment(
    'USE_FUNCTIONS_EMULATOR',
    defaultValue: false,
  );
  const emulatorHost = String.fromEnvironment(
    'EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  try {
    await Firebase.initializeApp();

    if (useEmulator) {
      await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
      await FirebaseStorage.instance.useStorageEmulator(emulatorHost, 9199);
      FirebaseFunctions.instance.useFunctionsEmulator(emulatorHost, 5001);
    } else if (useFunctionsEmulator) {
      FirebaseFunctions.instance.useFunctionsEmulator(emulatorHost, 5001);
    }

    return const FirebaseBootstrapResult(
      isReady: true,
      usingEmulator: useEmulator,
    );
  } catch (e) {
    return FirebaseBootstrapResult(
      isReady: false,
      errorMessage: e.toString(),
    );
  }
}

/// Shown instead of crashing when Firebase config (`google-services.json` or
/// `firebase_options.dart`) is missing or invalid.
class FirebaseConfigRequiredScreen extends StatelessWidget {
  const FirebaseConfigRequiredScreen({super.key, required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.settings_suggest_rounded,
                        color: AppColors.warning,
                        size: 28,
                      ),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Firebase Configuration Required',
                          style: AppTextStyles.headline,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Regain AI could not initialize Firebase. No fake data or offline bypass will be used.',
                    style: AppTextStyles.body,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'To fix this:\n'
                    '1. Add android/app/google-services.json from Firebase Console.\n'
                    '2. Enable Email/Password & Google Sign-In in Firebase Auth.\n'
                    '3. Deploy Firestore rules, Storage rules, and Cloud Functions.\n'
                    '4. Rebuild the app.',
                    style: AppTextStyles.bodyMuted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      errorMessage,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
