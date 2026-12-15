import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:regain_ai/core/firebase/firebase_bootstrap.dart';
import 'package:regain_ai/core/router/app_router.dart';
import 'package:regain_ai/core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bootstrap = await bootstrapFirebase();
  runApp(
    ProviderScope(
      child: RegainApp(bootstrap: bootstrap),
    ),
  );
}

class RegainApp extends ConsumerWidget {
  const RegainApp({super.key, required this.bootstrap});

  final FirebaseBootstrapResult bootstrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = buildAppTheme();

    if (!bootstrap.isReady) {
      return MaterialApp(
        title: 'Regain AI',
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: FirebaseConfigRequiredScreen(
          errorMessage: bootstrap.errorMessage ?? 'Unknown Firebase error',
        ),
      );
    }

    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Regain AI',
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: router,
    );
  }
}
