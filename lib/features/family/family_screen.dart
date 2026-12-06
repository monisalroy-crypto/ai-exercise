import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/family.dart';
import '../../state/providers.dart';

/// Family team challenge. Works without accounts or servers: family members
/// send each other short codes in any messaging app.
class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(familyChallengeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Family team challenge')),
      body: c == null ? const _Start() : _Active(challenge: c),
    );
  }
}

class _Start extends ConsumerWidget {
  const _Start();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Everyone\'s active minutes add up to one family goal. No rankings: you see the team total, '
          'not who did most. Each person keeps using their own phone.',
          style: text.bodyLarge,
        ),
        const SizedBox(height: 16),
        Text('Start a challenge', style: text.titleMedium),
        for (final (title, minutes, days) in challengeIdeas)
          Card(
            child: ListTile(
              title: Text(title),
              subtitle: Text('$minutes minutes together in $days days'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final now = DateTime.now();
                ref
                    .read(familyChallengeProvider.notifier)
                    .set(
                      FamilyChallenge(
                        id: uuid.v4().substring(0, 8),
                        title: title,
                        goalMinutes: minutes,
                        days: days,
                        start: DateTime(now.year, now.month, now.day),
                      ),
                    );
              },
            ),
          ),
        const SizedBox(height: 16),
        Text('Someone already started one?', style: text.titleMedium),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.content_paste),
          label: const Text('Join with their message'),
          onPressed: () => _paste(context, ref),
        ),
      ],
    );
  }
}

class _Active extends ConsumerWidget {
  const _Active({required this.challenge});
  final FamilyChallenge challenge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = challenge;
    final text = Theme.of(context).textTheme;
    final profiles = ref.watch(profilesProvider);
    final localNames = {for (final p in profiles) p.name};
    final mine = ref.watch(phoneTeamMinutesProvider);
    final others = {
      for (final e in c.updates.entries)
        if (!localNames.contains(e.key)) e.key: e.value,
    };
    final total = mine + others.values.fold(0, (a, b) => a + b);
    final pct = (total / c.goalMinutes).clamp(0.0, 1.0);
    final now = DateTime.now();
    final daysLeft = c.end.difference(DateTime(now.year, now.month, now.day)).inDays;
    final over = !c.activeOn(now);
    final phoneName = profiles.map((p) => p.name).join(' & ').replaceAll('|', ' ');
    final fmt = DateFormat.MMMd();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(c.title, style: text.headlineSmall),
        Text('${fmt.format(c.start)} to ${fmt.format(DateTime(c.end.year, c.end.month, c.end.day - 1))}'),
        const SizedBox(height: 16),
        Text('Together: $total of ${c.goalMinutes} minutes', style: text.titleLarge),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: pct, minHeight: 14, borderRadius: BorderRadius.circular(7)),
        const SizedBox(height: 8),
        Text(switch (pct) {
          >= 1 => 'You did it, together! 🎉',
          >= 0.75 => 'Nearly there. One more push as a team.',
          >= 0.5 => 'Halfway there. Great teamwork.',
          > 0 => 'Off to a good start.',
          _ => 'Every minute counts, from anyone in the family.',
        }),
        if (over)
          Text('This challenge has finished.', style: text.bodyMedium)
        else
          Text('$daysLeft ${daysLeft == 1 ? 'day' : 'days'} left'),
        const SizedBox(height: 16),
        Text('Team', style: text.titleMedium),
        for (final n in [...localNames, ...others.keys])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.favorite_outline),
            title: Text(n),
            subtitle: Text(localNames.contains(n) ? 'On this phone' : 'Sent an update'),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Invite family'),
              onPressed: () => SharePlus.instance.share(
                ShareParams(
                  text:
                      'Join our family challenge "${c.title}" in AI Exercise: ${c.goalMinutes} minutes together. '
                      'Open Progress > Family team challenge > Join, and paste this message.\n\n${c.joinCode}',
                ),
              ),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.send_outlined),
              label: const Text('Send our minutes'),
              onPressed: () => SharePlus.instance.share(
                ShareParams(
                  text:
                      '$phoneName: $mine active minutes for "${c.title}" so far. '
                      'Paste this in AI Exercise to add it to the team total.\n\n${c.updateCode(phoneName, mine)}',
                ),
              ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.content_paste),
              label: const Text('Add a family update'),
              onPressed: () => _paste(context, ref),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.celebration_outlined),
              label: const Text('Send a cheer'),
              onPressed: () => _cheer(context),
            ),
          ],
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: () => ref.read(familyChallengeProvider.notifier).set(null),
          child: Text(over ? 'Start a new challenge' : 'End this challenge'),
        ),
        Text(
          'Codes are sent by you through your own messaging app. Nothing is uploaded by AI Exercise.',
          style: text.bodySmall,
        ),
      ],
    );
  }
}

Future<void> _cheer(BuildContext context) async {
  const cheers = [
    'Proud of you! Keep going 💪',
    'Every minute counts. You\'ve got this!',
    'Great job moving today!',
    'Let\'s go for a walk together this week?',
  ];
  final pick = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [for (final c in cheers) ListTile(title: Text(c), onTap: () => Navigator.pop(ctx, c))],
      ),
    ),
  );
  if (pick != null) await SharePlus.instance.share(ShareParams(text: pick));
}

Future<void> _paste(BuildContext context, WidgetRef ref) async {
  final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
  if (!context.mounted) return;
  final field = TextEditingController(text: parseFamilyCode(clip) == null ? '' : clip);
  final text = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Paste the message'),
      content: TextField(
        controller: field,
        maxLines: 4,
        decoration: const InputDecoration(hintText: 'Paste the whole message from your family member'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, field.text), child: const Text('Add')),
      ],
    ),
  );
  if (text == null || !context.mounted) return;
  final code = parseFamilyCode(text);
  final notifier = ref.read(familyChallengeProvider.notifier);
  final current = ref.read(familyChallengeProvider);
  String msg;
  switch (code) {
    case JoinCode(:final challenge):
      if (current != null && current.id == challenge.id) {
        msg = 'You\'re already in this challenge.';
      } else {
        await notifier.set(challenge);
        msg = 'Joined "${challenge.title}".';
      }
    case UpdateCode(:final challengeId, :final name, :final minutes):
      if (current == null || current.id != challengeId) {
        msg = 'That update is for a different challenge. Ask them for the invite message first.';
      } else {
        await notifier.set(current.withUpdate(name, minutes));
        msg = 'Added $name\'s minutes to the team.';
      }
    case null:
      msg = 'No family code found in that message.';
  }
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
