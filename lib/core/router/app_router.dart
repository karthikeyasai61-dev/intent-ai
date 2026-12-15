import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:regain_ai/core/widgets/app_shell.dart';
import 'package:regain_ai/features/auth/presentation/auth_controller.dart';
import 'package:regain_ai/features/auth/presentation/onboarding_screen.dart';
import 'package:regain_ai/features/auth/presentation/sign_in_screen.dart';
import 'package:regain_ai/features/career/presentation/career_screen.dart';
import 'package:regain_ai/features/focus/presentation/focus_screen.dart';
import 'package:regain_ai/features/home/presentation/home_screen.dart';
import 'package:regain_ai/features/planner/presentation/planner_screen.dart';
import 'package:regain_ai/features/profile/presentation/profile_screen.dart';

abstract final class AppRoutes {
  static const String signIn = '/sign-in';
  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String focus = '/focus';
  static const String planner = '/planner';
  static const String career = '/career';
  static const String profile = '/profile';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen(authStateProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(studentProfileProvider, (_, _) => refreshNotifier.refresh());
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authAsync = ref.read(authStateProvider);
      if (authAsync.isLoading) return null;

      final user = authAsync.value;
      final loc = state.matchedLocation;

      if (user == null) {
        return loc == AppRoutes.signIn ? null : AppRoutes.signIn;
      }

      final profileAsync = ref.read(studentProfileProvider);
      if (profileAsync.isLoading) return null;

      final profile = profileAsync.value;
      final needsOnboarding = profile == null || !profile.onboardingComplete;

      if (needsOnboarding) {
        return loc == AppRoutes.onboarding ? null : AppRoutes.onboarding;
      }

      if (loc == AppRoutes.signIn || loc == AppRoutes.onboarding) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.focus,
                builder: (context, state) => const FocusScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.planner,
                builder: (context, state) => const PlannerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.career,
                builder: (context, state) => const CareerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
