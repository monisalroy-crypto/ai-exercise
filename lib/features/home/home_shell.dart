import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auto_backup.dart';
import '../../app.dart';
import '../../core/home_widget_sync.dart';
import '../../core/notifications.dart';
import '../../state/scroll_swap_provider.dart';
import '../../state/providers.dart';
import '../../state/reminder_sync.dart';
import '../explore/explore_tab.dart';
import '../food/food_tab.dart';
import '../help/help.dart';
import '../settings/lock_screen.dart';
import '../food/kid_food_tab.dart';
import '../safety/safety_widgets.dart';
import '../progress/progress_tab.dart';
import 'plan_tab.dart';
import 'today_tab.dart';

/// Which bottom tab is open, so other screens (such as Today) can switch to Explore.
final homeTabProvider = NotifierProvider<HomeTab, int>(HomeTab.new);

class HomeTab extends Notifier<int> {
  @override
  int build() => 0;
  void show(int tab) => state = tab;
  static const explore = 4;
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

/// What the home-screen widget shows, kept in step with the plan and activity.
final _widgetLinesProvider = Provider(
  (ref) => widgetLines(
    profile: ref.watch(activeProfileProvider),
    plan: ref.watch(planProvider),
    activity: ref.watch(allActivityProvider),
    now: DateTime.now(),
  ),
);

class _HomeShellState extends ConsumerState<HomeShell> {
  static const _titles = ['Today', 'My plan', 'Food', 'Progress', 'Explore'];

  /// Swap-moment reminders open their quick move when tapped. A profile PIN still applies (see the router).
  Future<void> _listenForNotificationTaps() async {
    final router = ref.read(routerProvider);
    final first = await Reminders.instance.listenForTaps(router.push);
    if (first != null && mounted) router.push(first);
  }

  @override
  void initState() {
    super.initState();
    // Refresh the reminder wording each time the app opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(healthProvider.notifier).refresh();
      if (ref.read(settingsProvider).remindersOn) syncReminder(ref);
      syncHomeWidget(ref.read(_widgetLinesProvider));
      AutoBackup(ref.read(storageProvider)).runIfDue();
      ref.read(scrollSwapProvider.notifier).sync();
      _listenForNotificationTaps();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(lockedProvider)) return const LockScreen();
    final index = ref.watch(homeTabProvider);
    ref.listen(activeProfileIdProvider, (_, _) => ref.read(healthProvider.notifier).refresh());
    ref.listen(allActivityProvider, (_, _) {
      if (ref.read(settingsProvider).remindersOn) syncReminder(ref);
    });
    ref.listen(_widgetLinesProvider, (_, w) => syncHomeWidget(w));
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[index]),
        actions: [
          IconButton(
            tooltip: 'How this screen works',
            icon: const Icon(Icons.help_outline),
            onPressed: () => showTabHelp(context, index),
          ),
          IconButton(
            tooltip: 'Stop and get help',
            icon: Icon(Icons.health_and_safety_outlined, color: Theme.of(context).colorScheme.error),
            onPressed: () => showGetHelp(context, ref),
          ),
          IconButton(
            tooltip: 'Exercise library',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/library'),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: IndexedStack(
        index: index,
        children: [
          const TodayTab(),
          const PlanTab(),
          if ((ref.watch(activeProfileProvider)?.age ?? 18) < 13) const KidFoodTab() else const FoodTab(),
          const ProgressTab(),
          const ExploreTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => ref.read(homeTabProvider.notifier).show(i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Today'),
          NavigationDestination(
            icon: Icon(Icons.calendar_view_week_outlined),
            selectedIcon: Icon(Icons.calendar_view_week),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant),
            label: 'Food',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Progress',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Explore',
          ),
        ],
      ),
    );
  }
}
