import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/plan_builder.dart';
import '../../domain/programs.dart';
import '../../state/providers.dart';
import '../library/library_screen.dart' show levelLabel;
import '../onboarding/labels.dart';

/// Ready-made programs the person can follow instead of the automatic plan.
class ProgramsScreen extends ConsumerWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final choice = ref.watch(programChoiceProvider);
    final active = ref.watch(activeProgramProvider);
    final text = Theme.of(context).textTheme;
    final finished = choice != null && active == null ? programById(choice.id) : null;
    final fits = {for (final pr in programs) pr.id: programFits(profile, pr)};
    final ordered = [...programs.where((p) => fits[p.id]!), ...programs.where((p) => !fits[p.id]!)];

    return Scaffold(
      appBar: AppBar(title: const Text('Programs')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Pick a ready-made program, or keep the plan the app builds for you. '
            'Every move is still checked against your body, age, conditions and equipment.',
            style: text.bodyMedium,
          ),
          if (active != null)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: Text('Following: ${active.$1.title}'),
                subtitle: Text('Week ${active.$2} of ${active.$1.weeks}'),
                trailing: TextButton(
                  onPressed: () => ref.read(programChoiceProvider.notifier).stop(),
                  child: const Text('Stop'),
                ),
              ),
            ),
          if (finished != null)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: Text('You finished ${finished.title}!'),
                subtitle: const Text('Your usual plan is back. Pick another program whenever you like.'),
                trailing: TextButton(
                  onPressed: () => ref.read(programChoiceProvider.notifier).stop(),
                  child: const Text('OK'),
                ),
              ),
            ),
          for (final pr in ordered)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(pr.title, style: text.titleMedium),
                    Text(
                      '${pr.daysPerWeek} days a week · ${pr.weeks} weeks · ${levelLabel(pr.level)}'
                      '${pr.needs.isEmpty ? ' · No equipment' : ' · Best with ${pr.needs.map(equipmentLabel).join(' or ').toLowerCase()}'}',
                      style: text.labelMedium,
                    ),
                    Text(pr.blurb),
                    if (pr.forWho.isNotEmpty) Text('For: ${pr.forWho}', style: text.bodySmall),
                    Align(
                      alignment: Alignment.centerRight,
                      child: active?.$1.id == pr.id
                          ? const Chip(label: Text('Following'))
                          : fits[pr.id]!
                          ? FilledButton.tonal(
                              onPressed: () async {
                                await ref.read(programChoiceProvider.notifier).start(pr.id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('${pr.title} is now your plan. See the Plan tab.')),
                                  );
                                }
                              },
                              child: const Text('Start'),
                            )
                          : const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text('Not for you right now'),
                            ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
