import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/symptoms/symptoms_screen.dart';
import 'features/breathe/breathe_screen.dart';

import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'domain/models.dart' show AppLook, ProfileLook;
import 'domain/exercise_library.dart';
import 'features/food/meal_plan_screen.dart';
import 'features/family/family_screen.dart';
import 'features/explore/explore_tab.dart';
import 'features/physio/physio_screen.dart';
import 'features/help/help.dart';
import 'features/coach/coach_screen.dart';
import 'features/coach/my_coach_screen.dart';
import 'features/progress/exercise_log_screen.dart';
import 'features/progress/history_screen.dart';
import 'features/progress/timeline_screen.dart';
import 'features/progress/trends_screen.dart';
import 'features/progress/reports_screen.dart';
import 'features/home/home_shell.dart';
import 'features/cardio/cardio_screen.dart';
import 'features/cardio/cardio_session_screen.dart';
import 'features/gym/my_exercises_screen.dart';
import 'features/library/exercise_detail_screen.dart';
import 'features/library/library_screen.dart';
import 'features/skills/skill_paths_screen.dart';
import 'features/programs/programs_screen.dart';
import 'features/tools/tools_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/scan/body_progress_screen.dart';
import 'features/scan/body_scan_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/workout/form_check_screen.dart';
import 'features/workout/snack_screen.dart';
import 'features/workout/workout_session_screen.dart';
import 'state/providers.dart';
import 'features/alone/alone_screens.dart';
import 'features/fitness_check/fitness_check_screen.dart';
import 'features/motion/motion_screens.dart';
import 'features/lessons/lessons_screen.dart';
import 'features/watch_data/watch_data_screen.dart';
import 'features/weather/weather_screens.dart';
import 'features/export/spreadsheet_screen.dart';
import 'domain/kids_games.dart';
import 'features/kids/kids_games_screen.dart';
import 'features/week_story/week_story_screen.dart';
import 'domain/micro_workouts.dart';
import 'features/scroll_swap/micro_workout_screen.dart';
import 'features/scroll_swap/scroll_swap_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final hasProfile = ref.read(profilesProvider).isNotEmpty;
      if (!hasProfile && state.matchedLocation != '/setup') return '/setup';
      // Workouts stay on hold until a doctor's OK is confirmed.
      final loc = state.matchedLocation;
      // Links from shortcuts or the Quick Settings tile never skip a profile PIN.
      if (ref.read(lockedProvider) && loc != '/') return '/';
      final exercising =
          loc.startsWith('/workout') ||
          loc.startsWith('/snack') ||
          loc.startsWith('/micro') ||
          loc.startsWith('/form-check') ||
          loc.startsWith('/cardio/session');
      if (exercising && (ref.read(planProvider)?.blocked ?? false)) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeShell()),
      GoRoute(
        path: '/setup',
        builder: (_, s) => OnboardingScreen(
          editProfileId: s.uri.queryParameters['edit'],
          addChild: s.uri.queryParameters['child'] == '1',
        ),
      ),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/library', builder: (_, _) => const LibraryScreen()),
      GoRoute(path: '/my-exercises', builder: (_, _) => const MyExercisesScreen()),
      GoRoute(path: '/cardio', builder: (_, _) => const CardioScreen()),
      GoRoute(
        path: '/cardio/session',
        builder: (_, s) => CardioSessionScreen(
          planId: s.uri.queryParameters['plan'],
          week: int.tryParse(s.uri.queryParameters['w'] ?? ''),
          session: int.tryParse(s.uri.queryParameters['s'] ?? ''),
          free: s.uri.queryParameters['free'],
        ),
      ),
      GoRoute(path: '/skills', builder: (_, _) => const SkillPathsScreen()),
      GoRoute(path: '/programs', builder: (_, _) => const ProgramsScreen()),
      GoRoute(
        path: '/explore',
        builder: (_, _) => Scaffold(appBar: AppBar(title: const Text('Explore')), body: const ExploreTab()),
      ),
      GoRoute(path: '/tools', builder: (_, _) => const ToolsScreen()),
      GoRoute(path: '/alone-check', builder: (_, _) => const AloneCheckScreen()),
      GoRoute(path: '/fitness-check', builder: (_, _) => const FitnessCheckScreen()),
      GoRoute(path: '/sway', builder: (_, _) => const SwayTestScreen()),
      GoRoute(path: '/week-story', builder: (_, _) => const WeekStoryScreen()),
      GoRoute(path: '/kids-games', builder: (_, _) => const KidsGamesScreen()),
      GoRoute(
        path: '/kids-games/:game',
        builder: (_, s) => KidsGamePlayScreen(
          game: KidsGame.values.firstWhere((g) => g.name == s.pathParameters['game'], orElse: () => KidsGame.bubbles),
        ),
      ),
      GoRoute(path: '/lessons', builder: (_, _) => const LessonsScreen()),
      GoRoute(path: '/fasting', builder: (_, _) => const FastingScreen()),
      GoRoute(path: '/watch-data', builder: (_, _) => const WatchDataScreen()),
      GoRoute(path: '/weather', builder: (_, _) => const WeatherSettingsScreen()),
      GoRoute(path: '/spreadsheets', builder: (_, _) => const SpreadsheetScreen()),
      GoRoute(
        path: '/exercise/:id',
        builder: (_, s) => ExerciseDetailScreen(exercise: exercisesById[s.pathParameters['id']]!),
      ),
      GoRoute(
        path: '/form-check/:id',
        builder: (_, s) =>
            FormCheckScreen(exercise: s.pathParameters['id'] == 'auto' ? null : exercisesById[s.pathParameters['id']]!),
      ),
      GoRoute(path: '/body-scan', builder: (_, _) => const BodyScanScreen()),
      GoRoute(path: '/body-progress', builder: (_, _) => const BodyProgressScreen()),
      GoRoute(
        path: '/snack/:id',
        builder: (_, s) => SnackScreen(snack: snacks.firstWhere((x) => x.id == s.pathParameters['id'])),
      ),
      GoRoute(
        path: '/micro/:id',
        builder: (_, s) => MicroWorkoutScreen(
          workout: microWorkoutById(s.pathParameters['id'] ?? '') ?? microWorkouts[1],
          from: s.uri.queryParameters['from'],
        ),
      ),
      GoRoute(path: '/scroll-swap', builder: (_, _) => const ScrollSwapScreen()),
      GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen()),
      GoRoute(path: '/history', builder: (_, _) => const HistoryScreen()),
      GoRoute(path: '/timeline', builder: (_, _) => const TimelineScreen()),
      GoRoute(
        path: '/history/:id',
        builder: (_, s) => ExerciseLogScreen(exerciseId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/trends', builder: (_, _) => const TrendsScreen()),
      GoRoute(path: '/symptoms', builder: (_, _) => const SymptomsScreen()),
      GoRoute(path: '/coach', builder: (_, _) => const CoachHomeScreen()),
      GoRoute(
        path: '/coach/:id',
        builder: (_, s) => CoachClientScreen(clientId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/my-coach', builder: (_, _) => const MyCoachScreen()),
      GoRoute(path: '/physio', builder: (_, _) => const PhysioScreen()),
      GoRoute(path: '/family', builder: (_, _) => const FamilyScreen()),
      GoRoute(path: '/meal-plan', builder: (_, _) => const MealPlanScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeTourScreen()),
      GoRoute(
        path: '/breathe',
        builder: (_, s) => BreatheScreen(windDown: s.uri.queryParameters['wind'] == '1'),
      ),
      GoRoute(
        path: '/workout',
        builder: (_, s) => WorkoutSessionScreen(
          starter: s.uri.queryParameters['starter'] == '1',
          favourite: int.tryParse(s.uri.queryParameters['fav'] ?? ''),
          minutes: int.tryParse(s.uri.queryParameters['min'] ?? ''),
          routine: s.uri.queryParameters['stretch'],
        ),
      ),
    ],
  );
});

class AiExerciseApp extends ConsumerWidget {
  const AiExerciseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final look = ref.watch(activeProfileProvider)?.effectiveLook ?? AppLook.standard;
    final router = ref.watch(routerProvider);
    ref.watch(myExercisesProvider); // puts the person's own exercises into the lookup
    ref.watch(watchSyncProvider); // today's session to the Pixel Watch app, if there is one
    ref.watch(watchInboxProvider); // sessions finished on the watch
    return MaterialApp.router(
      title: 'AI Exercise',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, highContrast: settings.highContrast, look: look),
      darkTheme: buildTheme(Brightness.dark, highContrast: settings.highContrast, look: look),
      themeMode: switch (settings.darkMode) {
        null => ThemeMode.system,
        true => ThemeMode.dark,
        false => ThemeMode.light,
      },
      routerConfig: router,
      builder: (context, child) {
        // Text size from Settings; simple mode (and children) and the easy-to-read look get at least 1.3x.
        final simple = ref.watch(activeProfileProvider)?.simpleMode ?? false;
        final minScale = [settings.textScale, if (simple || look == AppLook.easyRead) 1.3].reduce((a, b) => a > b ? a : b);
        final guarded = AloneAlarmOverlay(child: child!);
        if (minScale <= 1.0) return guarded;
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: minScale)),
          child: guarded,
        );
      },
    );
  }
}
