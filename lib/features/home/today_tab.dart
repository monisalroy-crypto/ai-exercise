import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../kids/pet_card.dart';
import '../../domain/cardio.dart';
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
import 'week_tools.dart';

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
        Text(
          DateFormat.MMMMEEEEd().format(now).toUpperCase(),
          style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 1.2),
        ),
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
        // Today's session: the one clear next step
        Card(
          color: scheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.age < 13 ? "Today's mission" : "Today's session",
                  style: text.labelLarge?.copyWith(color: scheme.onSecondaryContainer),
                ),
                const SizedBox(height: 4),
                Text(today.title, style: text.headlineSmall?.copyWith(color: scheme.onSecondaryContainer)),
                const SizedBox(height: 4),
                Text(
                  hasSession
                      ? 'About ${estimateMinutes(today)} minutes. The app guides you one exercise at a time, with timers.'
                      : 'Rest day. Enjoy it. Gentle stretches are below if you want them.',
                  style: text.bodyMedium?.copyWith(color: scheme.onSecondaryContainer),
                ),
                if (hasSession) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(textStyle: text.titleMedium),
                      icon: Icon(doneToday ? Icons.replay : Icons.play_arrow_rounded),
                      label: Text(
                        savedSession(ref) != null
                            ? 'Continue today\'s workout'
                            : doneToday
                            ? 'Do it again'
                            : (profile.age < 13 ? 'Let\'s go!' : 'Start today\'s workout'),
                      ),
                      onPressed: () => context.push('/workout'),
                    ),
                  ),
                  if (!doneToday)
                    Center(
                      child: TextButton(
                        onPressed: () => pickSessionLength(context),
                        child: Text(
                          'Short on time? Pick how many minutes',
                          style: TextStyle(color: scheme.onSecondaryContainer),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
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
        const WeekToolsRow(),
        const BlockCheckCard(),
        const SizedBox(height: 8),
        const IllnessCard(),
        const SizedBox(height: 8),
        const MoveBreakButton(),
        const SizedBox(height: 8),
        const BreatheRow(),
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

        if (ref.watch(healthProvider) case final h when h.fetched != null)
          _ActionCard(
            icon: Icons.watch_outlined,
            title: 'From your watch',
            subtitle: [
              if (h.stepsToday != null) '${NumberFormat.decimalPattern().format(h.stepsToday)} steps today',
              if (h.restingHeartRate != null) 'resting heart rate ${h.restingHeartRate} bpm',
              if (h.stepsToday == null && h.restingHeartRate == null)
                'No data yet. Open the Google Health app to sync.',
            ].join(' · '),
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
        const SectionHeader('More ways to move'),
        for (final c in homeOrder(profile.goal))
          ?switch (c) {
            HomeCard.quickMoves => _ActionCard(
              icon: Icons.bolt_outlined,
              title: 'Quick 1-minute moves',
              subtitle: 'Busy day? Tap one. Even a minute counts.',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in snacks)
                    ActionChip(label: Text(s.title), onPressed: () => context.push('/snack/${s.id}')),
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
      ],
    );
  }
}

/// Progress towards the person's main goal, in a line or two, with one next step. The rest of Today is ordered by
/// the same goal (see [homeOrder]).
class GoalCard extends ConsumerWidget {
  const GoalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final logs = ref.watch(allActivityProvider);
    final food = ref.watch(foodProvider);
    final today = food.where((f) => f.date.year == now.year && f.date.month == now.month && f.date.day == now.day);
    final tracksFood = food.any((f) => now.difference(f.date).inDays < 7);
    final routines = stretchRoutines.where((r) => routineFits(r, suitsPerson(profile))).toList();
    final focus = goalFocus(
      profile: profile,
      now: now,
      logs: logs,
      weights: ref.watch(weightLogProvider),
      pains: ref.watch(painProvider),
      activeMinutesWeek: activeMinutesThisWeek(logs, now: now),
      guidelineMinutes: guidelineFor(profile.age).minutes,
      kcalToday: tracksFood ? today.fold<int>(0, (a, f) => a + f.calories) : null,
      kcalTarget: tracksFood ? ref.watch(nutritionTargetsProvider)?.calories : null,
      stepsToday: ref.watch(healthProvider).stepsToday,
      nameOf: (id) => exercisesById[id]?.name ?? id,
      stretchRoutineId: routines.firstOrNull?.id,
    );
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              children: [
                Icon(Icons.flag_outlined, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text('Your goal: ${focus.title}', style: text.titleMedium)),
              ],
            ),
            for (final l in focus.lines) Text(l),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => context.push(focus.route), child: Text(focus.action)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.icon, required this.title, required this.subtitle, this.child, this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    child: Icon(icon),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleMedium),
                        Text(subtitle, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  if (onTap != null) Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
              if (child != null) ...[const SizedBox(height: 12), child!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Soft circular progress ring.
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.value, this.child});
  final double value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Weekly progress ${(value.clamp(0.0, 1.0) * 100).round()} percent',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(v, scheme.primary, scheme.surfaceContainerHighest),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track);
  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final r = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(r, 0, math.pi * 2, false, paint);
    if (value > 0) {
      canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        paint
          ..color = color
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// One tap to make today gentler (pain flare-up) or equipment-free (travel).
/// 10-second morning check that adjusts today's session.
class _ReadinessCard extends ConsumerWidget {
  const _ReadinessCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final check = ref.watch(readinessCheckProvider);
    final scheme = Theme.of(context).colorScheme;
    if (check == null) {
      return Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: const Icon(Icons.wb_sunny_outlined),
          title: const Text('How are you today?'),
          subtitle: const Text('3 quick taps. Today\'s session adjusts to fit.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _askReadiness(context, ref),
        ),
      );
    }
    final r = ref.watch(readinessProvider);
    return Card(
      color: r == Readiness.ready ? null : scheme.tertiaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(switch (r) {
          Readiness.ready => Icons.check_circle_outline,
          Readiness.easier => Icons.slow_motion_video,
          Readiness.recovery => Icons.self_improvement,
        }),
        title: Text(readinessTitle(r)),
        subtitle: Text(readinessDetail(r)),
        trailing: TextButton(onPressed: () => _askReadiness(context, ref), child: const Text('Change')),
      ),
    );
  }
}

Future<void> _askReadiness(BuildContext context, WidgetRef ref) async {
  final old = ref.read(readinessCheckProvider);
  final watchSleep = ref.read(healthProvider).sleepMinutes;
  final age = ref.read(activeProfileProvider)?.age ?? 30;
  var sleep = old?.sleep ?? (watchSleep == null ? 1 : sleepScoreFor(watchSleep, age)),
      soreness = old?.soreness ?? 2,
      energy = old?.energy ?? 1;
  Widget row(String label, List<String> options, int value, ValueChanged<int> onPick) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleMedium),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          // Options are listed worst to best; stored as 0 (poor) to 2 (good).
          for (var i = 0; i < options.length; i++)
            ChoiceChip(label: Text(options[i]), selected: value == i, onSelected: (_) => onPick(i)),
        ],
      ),
    ],
  );
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Text('How are you today?', style: Theme.of(ctx).textTheme.titleLarge),
              row('Sleep last night', const ['Poor', 'Okay', 'Good'], sleep, (v) => setState(() => sleep = v)),
              Text(
                'Aim for ${sleepTargetText(ref.read(activeProfileProvider)?.age ?? 30)} a night.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              row(
                'Muscle soreness',
                const ['Very sore', 'A bit sore', 'Not sore'],
                soreness,
                (v) => setState(() => soreness = v),
              ),
              row('Energy', const ['Low', 'Normal', 'High'], energy, (v) => setState(() => energy = v)),
              Text(
                'A wellness estimate, not a medical test. For pain, use "Sore or in pain" instead.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Done')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok != true) return;
  await ref
      .read(readinessCheckProvider.notifier)
      .save(ReadinessCheck(date: DateTime.now(), sleep: sleep, soreness: soreness, energy: energy));
}

class _DayModeCard extends ConsumerWidget {
  const _DayModeCard({required this.mode});
  final DayMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(dayModeProvider.notifier);
    if (mode != DayMode.normal) {
      return Card(
        color: scheme.tertiaryContainer,
        child: ListTile(
          leading: Icon(
            mode == DayMode.flareUp ? Icons.healing_outlined : Icons.luggage_outlined,
            color: scheme.onTertiaryContainer,
          ),
          title: Text(
            mode == DayMode.flareUp ? 'Flare-up day is on' : 'Travel mode is on',
            style: TextStyle(color: scheme.onTertiaryContainer),
          ),
          subtitle: Text(
            '${mode == DayMode.flareUp ? 'Gentle, low-impact moves' : 'No equipment needed'}'
            '${switch (notifier.until) {
              final u? => ' until ${DateFormat.MMMEd().add_jm().format(u)}.',
              null => '.',
            }}',
            style: TextStyle(color: scheme.onTertiaryContainer),
          ),
          trailing: TextButton(onPressed: () => notifier.set(DayMode.normal), child: const Text('Turn off')),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Is today different?', style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.healing_outlined),
                  label: const Text('Sore or in pain'),
                  onPressed: () => notifier.set(DayMode.flareUp),
                ),
              ),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.luggage_outlined),
                  label: const Text('Away from home'),
                  onPressed: () async {
                    final week = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => SimpleDialog(
                        title: const Text('How long are you away?'),
                        children: [
                          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, false), child: const Text('Today')),
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('A week (hotel rooms, no equipment)'),
                          ),
                        ],
                      ),
                    );
                    if (week == null) return;
                    await notifier.set(DayMode.travel, length: Duration(days: week ? 7 : 1));
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown when a health answer means a doctor should be seen before exercise.
class _OnHold extends ConsumerWidget {
  const _OnHold({required this.profile, required this.message});
  final Profile profile;
  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Hello, ${profile.name}', style: text.headlineMedium),
        const SizedBox(height: 16),
        Card(
          color: scheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.medical_services_outlined, size: 40, color: scheme.onErrorContainer),
                const SizedBox(height: 12),
                Text('Workouts are on hold', style: text.titleLarge?.copyWith(color: scheme.onErrorContainer)),
                const SizedBox(height: 8),
                Text(message, style: text.bodyLarge?.copyWith(color: scheme.onErrorContainer)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Has a doctor said you can exercise?'),
                        content: const Text(
                          'Only tap Yes if a doctor or nurse has told you exercise is OK for you. '
                          'Your plan will start gently. Follow any limits they gave you.',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not yet')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await ref.read(profilesProvider.notifier).upsert(profile.copyWith(doctorCleared: true));
                    }
                  },
                  child: const Text('A doctor has said I can exercise'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('If you have chest pain now, call your local emergency number.'),
      ],
    );
  }
}

/// Saved favourite routines: start one instead of today's plan.
class _FavouritesCard extends ConsumerStatefulWidget {
  const _FavouritesCard();

  @override
  ConsumerState<_FavouritesCard> createState() => _FavouritesCardState();
}

class _FavouritesCardState extends ConsumerState<_FavouritesCard> {
  @override
  Widget build(BuildContext context) {
    ref.watch(activeProfileProvider);
    final favs = readFavourites(ref);
    if (favs.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('My favourites', style: Theme.of(context).textTheme.titleMedium),
            for (final (i, f) in favs.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.star),
                title: Text(f.name),
                subtitle: Text('${f.ids.length} exercises'),
                onTap: () => context.push('/workout?fav=$i'),
                trailing: IconButton(
                  tooltip: 'Remove ${f.name}',
                  icon: const Icon(Icons.close),
                  onPressed: () async {
                    await removeFavourite(ref, i);
                    setState(() {});
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Make me a session that fits": 5 minutes is the starter session, the rest fit today's plan into the time.
Future<void> pickSessionLength(BuildContext context) async {
  final m = await showModalBottomSheet<int>(
    isScrollControlled: true,
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('How much time do you have?', style: Theme.of(ctx).textTheme.titleMedium),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Any amount counts. Over the week, aim to work every major muscle at least twice.'),
            ),
            for (final m in const [5, 10, 15, 20, 30])
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$m minutes'),
                subtitle: m == 5 ? const Text('A quick starter: warm up, two moves, one stretch') : null,
                onTap: () => Navigator.pop(ctx, m),
              ),
          ],
        ),
      ),
    ),
  );
  if (m == null || !context.mounted) return;
  context.push(m == 5 ? '/workout?starter=1' : '/workout?min=$m');
}
