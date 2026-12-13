import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sms.dart' show quietly;
import '../../domain/conditions.dart';
import '../../domain/fasting.dart';
import '../../domain/lessons.dart';
import '../../state/providers.dart';

/// "Understand your pain": short lessons, the ones for your conditions first.
class LessonsScreen extends ConsumerWidget {
  const LessonsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(activeProfileProvider);
    final read = ref.watch(lessonsReadProvider);
    final list = lessonsFor(p?.conditionIds ?? const {});
    return Scaffold(
      appBar: AppBar(title: const Text('Understand your pain')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Short reads about pain and exercise, about 2 or 3 minutes each. Tap the speaker to listen instead.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 8),
          for (final l in list)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: ListTile(
                leading: Icon(read.contains(l.id) ? Icons.check_circle_outline : Icons.menu_book_outlined),
                title: Text(l.title),
                subtitle: Text('${l.minutes} min${read.contains(l.id) ? ' · read' : ''}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LessonScreen(lesson: l))),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'General information, not medical advice. Based on NICE (UK) guidance for back pain and osteoarthritis.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({super.key, required this.lesson});
  final Lesson lesson;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  final _tts = FlutterTts();
  bool _speaking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(lessonsReadProvider.notifier).markRead(widget.lesson.id),
    );
  }

  @override
  void dispose() {
    quietly(_tts.stop());
    super.dispose();
  }

  void _toggle() {
    if (_speaking) {
      quietly(_tts.stop());
    } else {
      quietly(_tts.speak('${widget.lesson.title}. ${widget.lesson.paragraphs.join(' ')}'));
    }
    setState(() => _speaking = !_speaking);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.lesson.title),
        actions: [
          IconButton(
            tooltip: _speaking ? 'Stop reading' : 'Read aloud',
            icon: Icon(_speaking ? Icons.stop_circle_outlined : Icons.volume_up_outlined),
            onPressed: _toggle,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final para in widget.lesson.paragraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(para, style: text.bodyLarge),
            ),
        ],
      ),
    );
  }
}

/// Turn fasting mode on or off (for example for Ramadan).
class FastingScreen extends ConsumerWidget {
  const FastingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(activeProfileProvider);
    final mode = ref.watch(fastingProvider);
    final now = DateTime.now();
    final on = mode.activeAt(now);
    final text = Theme.of(context).textTheme;
    if (p == null) return const Scaffold();
    final askFirst = p.conditionIds.where(fastingAskFirst.contains).map((id) => conditionById(id)?.label).nonNulls;
    final diabetes = p.conditionIds.contains('diabetes') || p.conditionIds.contains('low_sugar_medicine');
    return Scaffold(
      appBar: AppBar(title: const Text('Fasting mode')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'For religious fasts such as Ramadan. While it is on, sessions are lighter, nothing gets harder by '
            'itself, and Today shows the best times to exercise. It does not time your fast.',
            style: text.bodyLarge,
          ),
          if (p.age < fastingMinAge) ...[
            const SizedBox(height: 12),
            Text('Fasting mode is for ages $fastingMinAge and over.', style: text.titleMedium),
          ] else ...[
            if (askFirst.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.health_and_safety_outlined),
                  title: Text('Talk to your doctor before fasting (${askFirst.join(', ')}).'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('Fasting mode'),
              subtitle: Text(on ? 'On until ${DateFormat.yMMMd().format(mode.until!)}' : 'Off'),
              value: on,
              onChanged: (v) async {
                if (!v) return ref.read(fastingProvider.notifier).set(const FastingMode());
                final until = await showDatePicker(
                  context: context,
                  helpText: 'Last day of the fast',
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 60)),
                  initialDate: now.add(const Duration(days: 29)),
                );
                if (until != null) await ref.read(fastingProvider.notifier).set(FastingMode(until: until));
              },
            ),
            const SizedBox(height: 8),
            Text('Tips', style: text.titleMedium),
            for (final t in [...fastingTips, if (diabetes) ...fastingDiabetesTips])
              ListTile(leading: const Icon(Icons.check), title: Text(t)),
          ],
          Text('Source: Johns Hopkins Aramco Healthcare Ramadan health guide.', style: text.bodySmall),
        ],
      ),
    );
  }
}
