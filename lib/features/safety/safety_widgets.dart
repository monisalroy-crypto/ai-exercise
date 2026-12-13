import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../domain/safety.dart';
import '../../domain/recovery_rules.dart';
import '../../state/providers.dart';
import 'recovery_widgets.dart';

/// "Stop and get help" sheet. Reporting a warning sign stops exercise and turns
/// on safe mode until the person confirms they've seen a clinician.
Future<bool> showGetHelp(BuildContext context, WidgetRef ref) async {
  final profile = ref.read(activeProfileProvider);
  final pregnant = profile?.conditionIds.contains('pregnancy') ?? false;
  final child = (profile?.age ?? 18) < 13;
  final info = profile == null ? null : readEmergencyInfo(ref, profile.id);
  final reported = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final text = Theme.of(ctx).textTheme;
      final scheme = Theme.of(ctx).colorScheme;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.health_and_safety, color: scheme.error, size: 32),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Stop and get help', style: text.headlineSmall)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                child
                    ? 'Stop straight away and tell a grown-up if you have any of these:'
                    : 'Stop exercising straight away if you have any of these:',
              ),
              const SizedBox(height: 8),
              for (final s in [
                ...(child ? childWarningSigns : warningSigns),
                if (!child && (profile?.age ?? 18) < 18) headKnockSign,
                if (pregnant) ...pregnancyWarningSigns,
                if (profile?.conditionIds.contains('recent_surgery') ?? false) ...surgeryWarningSigns,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.circle, size: 8, color: scheme.error),
                      const SizedBox(width: 10),
                      Expanded(child: Text(s, style: text.bodyLarge)),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Card(
                color: scheme.errorContainer,
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'If symptoms are severe or don\'t go away within a few minutes of resting, '
                    'call your local emergency number now.',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const EmergencyCallButton(),
              const SizedBox(height: 8),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.wb_sunny_outlined),
                      label: const Text('Too hot'),
                      onPressed: () => showHeatHelp(ctx),
                    ),
                  ),
                  if (info != null && hasEmergencyInfo(info))
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.medical_information_outlined),
                        label: const Text('My info'),
                        onPressed: () => showEmergencyInfo(ctx, profile!.name, info),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.errorContainer,
                    foregroundColor: scheme.onErrorContainer,
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('I have one of these'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('I\'m OK')),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (reported == true && profile != null) {
    await ref.read(profilesProvider.notifier).upsert(profile.copyWith(safeMode: true));
    return true;
  }
  return false;
}

/// Before a session: how are you feeling? Returns true for a lighter session.
Future<bool?> showMoodCheck(BuildContext context, WidgetRef ref) async {
  final mood = await showModalBottomSheet<Mood>(
    isScrollControlled: true,
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final text = Theme.of(ctx).textTheme;
      Widget option(Mood m, IconData icon, String label) => ListTile(
        leading: Icon(icon, size: 30),
        title: Text(label, style: text.titleMedium),
        onTap: () => Navigator.pop(ctx, m),
      );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('How are you feeling today?', style: text.titleLarge),
                ),
                const SizedBox(height: 8),
                option(Mood.great, Icons.sentiment_very_satisfied_outlined, 'Great, full of energy'),
                option(Mood.okay, Icons.sentiment_satisfied_outlined, 'Okay'),
                option(Mood.low, Icons.sentiment_neutral_outlined, 'Tired or low on energy'),
                option(Mood.veryLow, Icons.sentiment_dissatisfied_outlined, 'Really down'),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (mood == null) return null;
  await ref.read(moodProvider.notifier).add(mood);
  if (!context.mounted) return false;
  if (showSupport(ref.read(moodProvider))) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.favorite_outline),
        title: const Text('Look after yourself'),
        content: Text(
          (ref.read(activeProfileProvider)?.age ?? 18) < 13
              ? 'Feeling sad for a while is hard, and it is not your fault. '
                    'Please tell a grown-up you trust, like a parent, carer or teacher.\n\n'
                    'If you feel like hurting yourself, tell a grown-up right now. '
                    'There are free helplines for children at findahelpline.com.'
              : 'Feeling down for a while is hard. Gentle movement can help, but it isn\'t enough on its own. '
                    'Talk to someone you trust or your doctor.\n\n'
                    'If you are thinking about harming yourself, call your local emergency number now, '
                    'or find a free helpline in your country at findahelpline.com.',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }
  return mood == Mood.low || mood == Mood.veryLow;
}

/// After a session: traffic-light pain check. Saves and returns the result.
Future<PainCheck?> showPainCheck(BuildContext context, WidgetRef ref) async {
  var level = 0.0;
  var kind = PainKind.none;
  final result = await showModalBottomSheet<PainCheck>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final text = Theme.of(ctx).textTheme;
        final check = PainCheck(
          date: DateTime.now(),
          level: level.round(),
          kind: kind == PainKind.none ? PainKind.ache : kind,
        );
        final advice = kind == PainKind.none && level == 0 ? PainAdvice.fine : adviseFor(check);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Any pain during or after?', style: text.titleLarge),
                  const SizedBox(height: 12),
                  Text('Pain level: ${level.round()} out of 10', style: text.titleMedium),
                  Slider(
                    value: level,
                    max: 10,
                    divisions: 10,
                    label: '${level.round()}',
                    onChanged: (v) => setState(() {
                      level = v;
                      if (v > 0 && kind == PainKind.none) kind = PainKind.ache;
                      if (v == 0) kind = PainKind.none;
                    }),
                  ),
                  if (level > 0)
                    // Chips wrap onto two lines at big text sizes; a segmented button would run off the screen.
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (k, label) in [
                          (PainKind.ache, 'Ache or stiffness'),
                          (PainKind.sharp, 'Sharp, shooting or locking'),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: (kind == PainKind.none ? PainKind.ache : kind) == k,
                            onSelected: (_) => setState(() => kind = k),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(padding: const EdgeInsets.all(14), child: Text(painMessage(advice))),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.pop(ctx, PainCheck(date: DateTime.now(), level: level.round(), kind: kind)),
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  if (result != null) await ref.read(painProvider.notifier).add(result);
  return result;
}

/// Card shown on Today while safe mode is on.
class SafeModeCard extends ConsumerWidget {
  const SafeModeCard({super.key, required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Safe mode is on', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'You reported a warning sign, so your plan is gentle only. Please see a doctor before doing more.',
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Turn off safe mode?'),
                    content: const Text(
                      'Only do this if a doctor or clinician has said it\'s OK to exercise normally.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('A clinician said OK')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(profilesProvider.notifier).upsert(profile.copyWith(safeMode: false));
                }
              },
              child: const Text('I\'ve seen a clinician'),
            ),
          ],
        ),
      ),
    );
  }
}
