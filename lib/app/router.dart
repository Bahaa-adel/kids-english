import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/speech/speech_service.dart';
import '../features/about_me/about_me_screen.dart';
import '../features/games/listen_choose_screen.dart';
import '../features/games/match_game_screen.dart';
import '../features/games/memory_game_screen.dart';
import '../features/games/review_game_screen.dart';
import '../features/games/sentence_builder_screen.dart';
import '../features/games/unit_quiz_screen.dart';
import '../features/home/home_screen.dart';
import '../features/letters/letter_detail_screen.dart';
import '../features/letters/letters_grid_screen.dart';
import '../features/letters/letters_quiz_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/parents/parents_screen.dart';
import '../features/rewards/stickers_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/splash/voice_help_screen.dart';
import '../features/unit/learn_screen.dart';
import '../features/unit/sentences_screen.dart';
import '../features/unit/unit_hub_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/voice-help',
        builder: (context, state) {
          final status = state.extra is VoiceCheckStatus
              ? state.extra as VoiceCheckStatus
              : VoiceCheckStatus.noEnglishVoice;
          return VoiceHelpScreen(initialStatus: status);
        },
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(isEditing: false),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const OnboardingScreen(isEditing: true),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/about-me',
        builder: (context, state) => const AboutMeScreen(),
      ),
      GoRoute(
        path: '/review',
        builder: (context, state) => const ReviewGameScreen(),
      ),
      GoRoute(
        path: '/stickers',
        builder: (context, state) => const StickersScreen(),
      ),
      GoRoute(
        path: '/parents',
        builder: (context, state) => const ParentsScreen(),
      ),
      GoRoute(
        path: '/letters',
        builder: (context, state) => const LettersGridScreen(),
      ),
      GoRoute(
        path: '/letters/quiz',
        builder: (context, state) => const LettersQuizScreen(),
      ),
      GoRoute(
        path: '/letters/:letter',
        builder: (context, state) {
          final letter = state.pathParameters['letter'] ?? 'A';
          return LetterDetailScreen(initialLetter: letter);
        },
      ),
      GoRoute(
        path: '/unit/:unitId',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return UnitHubScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/learn',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return LearnScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/listen',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return ListenChooseScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/match',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return MatchGameScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/memory',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return MemoryGameScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/sentences',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return SentencesScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/sentence-builder',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return SentenceBuilderScreen(unitId: unitId);
        },
      ),
      GoRoute(
        path: '/unit/:unitId/quiz',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? 'animals';
          return UnitQuizScreen(unitId: unitId);
        },
      ),
    ],
  );
});
