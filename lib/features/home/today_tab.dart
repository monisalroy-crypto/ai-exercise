import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../kids/pet_card.dart';
import '../../domain/cardio.dart';
import '../../domain/micro_workouts.dart';
import '../../domain/models.dart';
import '../../domain/readiness.dart';
import '../../domain/reminders.dart';
import '../../domain/safety.dart';
import '../../domain/exercise_library.dart' show exercisesById;
import '../../domain/goal_home.dart';
import '../../domain/guidelines.dart';
import '../../domain/plan_builder.dart' show suitsPerson;
import '../../domain/streaks.dart';
import '../../domain/stretching.dart';
import '../../domain/symptoms.dart';
import '../../domain/programs.dart' show programById;
import '../../core/health_service.dart' show sleepScoreFor;
import '../../state/providers.dart';
import '../weather/weather_screens.dart';
import '../help/help.dart';
import '../programs/programs_screen.dart' show WhatNextCard;
import '../safety/recovery_widgets.dart';
import '../safety/safety_widgets.dart';
import '../workout/snack_screen.dart';
import '../workout/workout_session_screen.dart';
import 'exercise_tile.dart';
import '../../core/theme.dart' show HeroColorsOf;
import 'home_shell.dart' show HomeTab, homeTabProvider;
import 'week_tools.dart';
part 'today_cards.dart';

const _encouragement = [
  'Every rep counts.',
  'Small steps add up to big changes.',
  'Showing up is the hardest part, and you\'re here.',
  'Move a little today, feel better tomorrow.',
  'Consistency beats intensity.',
  'Your future self will thank you.',
  'Strong is built one day at a time.',
];

String _greeting(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 18
    ? 'Good afternoon'
    : 'Good evening';

/// Rough session length: about 1 minute per set plus warm-up/cool-down holds.
int estimateMinutes(PlanDay day) {
  var seconds = 0;
  for (final p in day.all) {
    final sets = p.sets ?? p.exercise.sets;
    final hold = p.seconds ?? p.exercise.seconds;
    seconds += sets * (hold ?? 45) + (sets - 1) * 30;
  }
  return math.max(1, (seconds / 60).round());
}

class TodayTab extends ConsumerWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final plan = ref.watch(planProvider);
    final logs = ref.watch(allActivityProvider);
    if (profile == null || plan == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final today = plan.forWeekday(now.weekday);
    final streak = currentStreak(logs, now: now);
    final kid = profile.age < 13;
    final week = workoutsThisWeek(logs, now: now);
    final doneToday = logs.any((l) => l.date.year == now.year && l.date.month == now.month && l.date.day == now.day);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final scans = ref.watch(bodyScanProvider);
    final lastScan = scans.isEmpty ? null : (scans.toList()..sort((a, b) => a.date.compareTo(b.date))).last;
    final scanDue = lastScan == null || now.difference(lastScan.date).inDays >= 28;
    final cameraMoves = {
      for (final d in plan.days)
        for (final p in d.all)
          if (p.exercise.formCheck != null) p.exercise.id: p.exercise,
    }.values.toList();
    final hasSession = today.all.isNotEmpty;
    final noCamera = ref.watch(settingsProvider).noCamera;
    final pains = [...ref.watch(painProvider)]..sort((a, b) => a.date.compareTo(b.date));
    final lastPain = pains.lastOrNull;
    final askMorning =
        lastPain != null &&
        adviseFor(lastPain) == PainAdvice.okIfSettles &&
        DateTime(
              now.year,
              now.month,
              now.day,
            ).difference(DateTime(lastPain.date.year, lastPain.date.month, lastPain.date.day)).inDays ==
            1;

    if (plan.blocked) return _OnHold(profile: profile, message: plan.notes.first);
    final routines = stretchRoutines.where((r) => routineFits(r, suitsPerson(profile))).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(DateFormat.MMMMEEEEd().format(now), style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text('${_greeting(now)}, ${profile.name}', style: text.headlineMedium),
        const SizedBox(height: 4),
        Text(
          _encouragement[now.day % _encouragement.length],
          style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (profile.why.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '“${profile.why}”',
            style: text.titleMedium?.copyWith(fontStyle: FontStyle.italic, color: scheme.primary),
          ),
        ],
        if (!profile.actionPlan.isEmpty) ...[
          const SizedBox(height: 4),
          Text(profile.actionPlan.sentence, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        ],
        const WeatherCard(),
        const SizedBox(height: 20),
        if (ref.watch(coachPlanProvider) case final coach? when coach.note.trim().isNotEmpty)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Icon(Icons.sticky_note_2_outlined, color: scheme.primary),
              title: Text('Note from ${coach.coachName.isEmpty ? 'your coach' : coach.coachName}'),
              subtitle: Text(coach.note.trim()),
              onTap: () => context.push('/my-coach'),
            ),
          ),
        if (!ref.watch(seenTourProvider))
          Card(
            color: scheme.primaryContainer,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Icon(Icons.waving_hand_outlined, color: scheme.onPrimaryContainer, size: 32),
              title: Text('New here? See how it works', style: TextStyle(color: scheme.onPrimaryContainer)),
              subtitle: Text('A 30-second tour', style: TextStyle(color: scheme.onPrimaryContainer)),
              trailing: Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
              onTap: () => context.push('/welcome'),
            ),
          ),
        if (profile.safeMode) SafeModeCard(profile: profile),
        if (needsWelcomeBack(logs, now))
          Card(
            color: scheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(switch (freshStartMoment(now)) {
                    final m? => '$m, a fresh start',
                    null => 'Welcome back',
                  }, style: text.titleMedium?.copyWith(color: scheme.onTertiaryContainer)),
                  const SizedBox(height: 4),
                  Text(
                    'Life gets busy. No catching up needed: a 5-minute starter session is a great way back in.',
                    style: text.bodyMedium?.copyWith(color: scheme.onTertiaryContainer),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start 5-minute session'),
                    onPressed: () => context.push('/workout?starter=1'),
                  ),
                ],
              ),
            ),
          ),
        if (askMorning)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Yesterday you had some pain (${lastPain.level}/10). Is it worse this morning?',
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    spacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => ref
                            .read(painProvider.notifier)
                            .add(PainCheck(date: now, level: lastPain.level, worseNextMorning: true)),
                        child: const Text('Yes, worse'),
                      ),
                      OutlinedButton(
                        onPressed: () =>
                            ref.read(painProvider.notifier).add(PainCheck(date: now, level: 0, kind: PainKind.none)),
                        child: const Text('No, it settled'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

        if (hasSession && !doneToday && profile.age >= 13) const _ReadinessCard(),
        // Today's session: the one clear next step, on the blue-to-teal card (DESIGN.md section 2).
        _TodayHero(
          kid: profile.age < 13,
          title: today.title,
          about: hasSession
              ? 'About ${estimateMinutes(today)} minutes. The app guides you one exercise at a time, with timers.'
              : 'Rest day. Enjoy it. Gentle stretches are in Explore if you want them.',
          button: !hasSession
              ? null
              : savedSession(ref) != null
              ? 'Continue today\'s workout'
              : doneToday
              ? 'Do it again'
              : (profile.age < 13 ? 'Let\'s go!' : 'Start today\'s workout'),
          again: doneToday,
          onStart: () => context.push('/workout'),
          onShort: hasSession && !doneToday ? () => pickSessionLength(context) : null,
        ),
        if (hasSession) ...[
          const SizedBox(height: 4),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              leading: const Icon(Icons.list_alt_outlined),
              title: Text('See today\'s exercises (${today.all.length})'),
              subtitle: const Text('Tap any exercise to see how to do it'),
              children: dayContent(today),
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (!profile.simpleMode) const GoalCard(),
        if (ref.watch(programChoiceProvider) case final c? when ref.watch(activeProgramProvider) == null)
          if (programById(c.id) case final done?) WhatNextCard(finished: done),
        if (symptomAdvice(ref.watch(symptomProvider), now) case final tip?)
          Card(
            child: ListTile(
              leading: const Icon(Icons.spa_outlined),
              title: Text(tip),
              onTap: () => context.push('/symptoms'),
            ),
          ),
        const PetCard(),
        const _FavouritesCard(),
        const CrashCheckCard(),
        const EnergyCheckCard(),
        _DayModeCard(mode: ref.watch(dayModeProvider)),
        const BlockCheckCard(),
        const SizedBox(height: 8),
        const IllnessCard(),
        const SizedBox(height: 12),
        // Week at a glance
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: ProgressRing(
                    value: profile.daysPerWeek == 0 ? 0 : week / profile.daysPerWeek,
                    child: Text('$week/${profile.daysPerWeek}', style: text.titleLarge),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('This week', style: text.titleMedium),
                      Text(
                        week >= profile.daysPerWeek
                            ? 'Weekly goal reached. Lovely work.'
                            : 'Sessions toward your weekly goal',
                        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      // Kids see a count that only goes up, never a streak (DESIGN.md: no streak pressure).
                      Row(
                        children: [
                          Icon(
                            kid ? Icons.star_outline : Icons.local_fire_department_outlined,
                            size: 20,
                            color: scheme.tertiary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              kid
                                  ? '${logs.length} ${logs.length == 1 ? 'workout' : 'workouts'} done so far'
                                  : '$streak-day streak',
                              style: text.labelLarge,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        if (plan.notes.isNotEmpty && (plan.gentleOnly || plan.notes.length > 1))
          Card(
            color: plan.gentleOnly ? scheme.errorContainer : scheme.secondaryContainer.withValues(alpha: 0.6),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(plan.gentleOnly ? Icons.health_and_safety_outlined : Icons.spa_outlined, size: 22),
                  const SizedBox(width: 12),
                  Expanded(child: Text(plan.notes.first)),
                ],
              ),
            ),
          ),

        const SizedBox(height: 16),
        const SectionHeader('Picked for you'),
        // The two most useful for the person's goal; everything else is in Explore.
        ...[
          for (final c in homeOrder(profile.goal))
          ?switch (c) {
            HomeCard.quickMoves => _ActionCard(
              icon: Icons.bolt_outlined,
              title: 'Quick 1 and 2 minute moves',
              subtitle: 'Busy day, or about to scroll? Tap one. Even a minute counts.',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in microWorkouts)
                    if (w.id != 'bed' && microFits(w, suitsPerson(profile)))
                      ActionChip(label: Text(w.title), onPressed: () => context.push('/micro/${w.id}')),
                  for (final s in snacks)
                    ActionChip(label: Text(s.title), onPressed: () => context.push('/snack/${s.id}')),
                  ActionChip(
                    avatar: const Icon(Icons.swap_horiz),
                    label: const Text('Swap scrolling for moves'),
                    onPressed: () => context.push('/scroll-swap'),
                  ),
                ],
              ),
            ),
            HomeCard.cardio => _ActionCard(
              icon: Icons.directions_walk,
              title: 'Walk, run and ride',
              subtitle: switch (ref.watch(cardioProgressProvider)) {
                final c? when cardioPlanById(c.planId) != null =>
                  '${cardioPlanById(c.planId)!.name}: ${c.done.length} of ${cardioPlanById(c.planId)!.sessionCount} done.',
                _ => 'Walking, start running, 5K and 10K, cycling and indoor cardio plans.',
              },
              onTap: () => context.push('/cardio'),
            ),
            HomeCard.stretch =>
              routines.isEmpty
                  ? null
                  : _ActionCard(
                      icon: Icons.self_improvement,
                      title: 'Stretch and loosen up',
                      subtitle: 'Short guided stretch routines. Move slowly and never stretch into pain.',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final r in routines)
                            ActionChip(
                              label: Text('${r.title} · ${r.minutes} min'),
                              tooltip: r.blurb,
                              onPressed: () => context.push('/workout?stretch=${r.id}'),
                            ),
                        ],
                      ),
                    ),
            HomeCard.camera =>
              !(cameraMoves.isNotEmpty && !noCamera && !profile.simpleMode)
                  ? null
                  : _ActionCard(
                      icon: Icons.videocam_outlined,
                      title: 'Check my form with the camera',
                      subtitle: 'Lean your phone against something 2 to 3 metres away. It counts reps and gives tips.',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.auto_awesome_outlined, size: 18),
                            label: const Text('Just move, it guesses'),
                            tooltip: 'Start any common move and the camera works out which one it is',
                            onPressed: () => context.push('/form-check/auto'),
                          ),
                          for (final e in cameraMoves)
                            ActionChip(label: Text(e.name), onPressed: () => context.push('/form-check/${e.id}')),
                        ],
                      ),
                    ),
            HomeCard.bodyProgress =>
              !(profile.age >= 18 && !noCamera && !profile.simpleMode && !profile.noNumbers)
                  ? null
                  : _ActionCard(
                      icon: Icons.accessibility_new,
                      title: lastScan == null ? 'Body progress photos' : 'Body progress',
                      subtitle: lastScan == null
                          ? 'See your posture and proportions, so you can track change.'
                          : scanDue
                          ? 'Time for your 4-weekly scan.'
                          : 'See your before and after.',
                      onTap: () => context.push(lastScan == null ? '/body-scan' : '/body-progress'),
                    ),
          },
        ].take(2),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Icon(Icons.grid_view_outlined, color: scheme.primary),
            title: const Text('Looking for something else?'),
            subtitle: const Text('Everything the app can do is in Explore.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ref.read(homeTabProvider.notifier).show(HomeTab.explore),
          ),
        ),
      ],
    );
  }
}

/// The big "today" card: blue-to-teal (sunny button for kids), one main button.
class _TodayHero extends StatelessWidget {
  const _TodayHero({
    required this.kid,
    required this.title,
    required this.about,
    required this.button,
    required this.again,
    required this.onStart,
    required this.onShort,
  });
  final bool kid;
  final String title;
  final String about;
  final String? button;
  final bool again;
  final VoidCallback onStart;
  final VoidCallback? onShort;

  @override
  Widget build(BuildContext context) {
    final hero = context.hero;
    final text = Theme.of(context).textTheme;
    final shape = Theme.of(context).cardTheme.shape;
    final radius = shape is RoundedRectangleBorder ? shape.borderRadius : BorderRadius.circular(24);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(gradient: hero.gradient, borderRadius: radius),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kid ? "Today's mission" : "Today's workout", style: text.labelLarge?.copyWith(color: hero.onHero)),
          const SizedBox(height: 4),
          Text(title, style: text.headlineSmall?.copyWith(color: hero.onHero)),
          const SizedBox(height: 4),
          Text(about, style: text.bodyMedium?.copyWith(color: hero.onHero)),
          if (button case final label?) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: hero.button,
                  foregroundColor: hero.onButton,
                  minimumSize: const Size.fromHeight(60),
                  textStyle: text.titleMedium,
                ),
                icon: Icon(again ? Icons.replay : Icons.play_arrow_rounded),
                label: Text(label),
                onPressed: onStart,
              ),
            ),
            if (onShort != null)
              Center(
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: hero.onHero),
                  onPressed: onShort,
                  child: const Text('Short on time? Pick how many minutes'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
