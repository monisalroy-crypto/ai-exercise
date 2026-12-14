part of 'today_tab.dart';

// Cards and small widgets used on Today.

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
