import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/reminders.dart';
import '../../state/providers.dart';
import '../coach/coach_screen.dart' show askText;

/// Kids' mode (under 13): a companion that grows with each workout. No notifications, no shop, never sad.
class PetCard extends ConsumerStatefulWidget {
  const PetCard({super.key});

  @override
  ConsumerState<PetCard> createState() => _PetCardState();
}

class _PetCardState extends ConsumerState<PetCard> {
  static const _icons = {
    PetStage.egg: Icons.egg_outlined,
    PetStage.baby: Icons.cruelty_free_outlined,
    PetStage.kid: Icons.pets,
    PetStage.grown: Icons.cruelty_free,
    PetStage.champion: Icons.emoji_events_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(activeProfileProvider);
    if (p == null || p.age >= 13) return const SizedBox.shrink();
    final storage = ref.watch(storageProvider);
    final name = storage.read<String>('petName:${p.id}') ?? 'Sprout';
    final logs = ref.watch(workoutLogProvider);
    final now = DateTime.now();
    final stage = petStage(logs.length);
    final next = workoutsToNextStage(logs.length);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(_icons[stage], size: 56, color: scheme.onTertiaryContainer, semanticLabel: 'Your buddy $name'),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, style: text.titleMedium?.copyWith(color: scheme.onTertiaryContainer)),
                      ),
                      IconButton(
                        tooltip: 'Rename your buddy',
                        icon: Icon(Icons.edit_outlined, color: scheme.onTertiaryContainer),
                        onPressed: () async {
                          final n = await askText(context, 'Your buddy\'s name', name);
                          if (n != null && n.trim().isNotEmpty) {
                            await storage.write('petName:${p.id}', n.trim().characters.take(20).toString());
                            if (mounted) setState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                  Text(
                    petMood(name, logs.isEmpty ? null : daysSinceLast(logs, now)),
                    style: TextStyle(color: scheme.onTertiaryContainer),
                  ),
                  if (next != null)
                    Text(
                      '$next more workout${next == 1 ? '' : 's'} until $name grows!',
                      style: text.bodySmall?.copyWith(color: scheme.onTertiaryContainer),
                    ),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => context.push('/kids-games'),
                    icon: const Icon(Icons.bubble_chart_outlined),
                    label: const Text('Play camera games'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
