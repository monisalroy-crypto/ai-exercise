import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/symptoms.dart';
import '../../state/providers.dart';

/// Symptom notes: periods, menopause or anything else. Private to this phone.
class SymptomsScreen extends ConsumerStatefulWidget {
  const SymptomsScreen({super.key});

  @override
  ConsumerState<SymptomsScreen> createState() => _SymptomsScreenState();
}

class _SymptomsScreenState extends ConsumerState<SymptomsScreen> {
  final _picked = <String>{};
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(symptomProvider);
    final now = DateTime.now();
    final t = Theme.of(context).textTheme;
    final advice = symptomAdvice(notes, now);
    final counts = symptomCounts(notes, now);
    final recent = [...notes]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(title: const Text('Symptom notes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Note periods, menopause symptoms or anything else that affects how you feel. It stays on this phone, '
            'isn\'t sent to a coach, and helps you spot patterns. Your plan doesn\'t change by cycle phase; on a rough '
            'day, a lighter session counts.',
          ),
          if (advice != null)
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ListTile(leading: const Icon(Icons.spa_outlined), title: Text(advice)),
            ),
          const SizedBox(height: 16),
          Text('How are you today?', style: t.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in symptomOptions)
                FilterChip(
                  label: Text(s),
                  selected: _picked.contains(s),
                  onSelected: (v) => setState(() => v ? _picked.add(s) : _picked.remove(s)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'Anything else (optional)'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save today\'s note'),
            onPressed: _picked.isEmpty && _note.text.trim().isEmpty
                ? null
                : () async {
                    await ref
                        .read(symptomProvider.notifier)
                        .add(SymptomNote(date: DateTime.now(), symptoms: {..._picked}, note: _note.text.trim()));
                    setState(() {
                      _picked.clear();
                      _note.clear();
                    });
                  },
          ),
          if (counts.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Past 30 days', style: t.titleMedium),
            for (final (s, n) in counts) Text('$s: $n day${n == 1 ? '' : 's'}'),
          ],
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Your notes', style: t.titleMedium),
            for (final n in recent.take(30))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(DateFormat.MMMEd().format(n.date)),
                subtitle: Text(
                  [n.symptoms.join(', '), if (n.note.isNotEmpty) n.note].where((x) => x.isNotEmpty).join('\n'),
                ),
                trailing: IconButton(
                  tooltip: 'Delete this note',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => ref.read(symptomProvider.notifier).remove(n.id),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
