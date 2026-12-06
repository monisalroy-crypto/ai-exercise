import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../state/providers.dart';
import '../library/exercise_demo.dart';

/// Steps through today's exercises one at a time and logs the session.
class WorkoutSessionScreen extends ConsumerStatefulWidget {
  const WorkoutSessionScreen({super.key});

  @override
  ConsumerState<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen> {
  late final List<PlannedExercise> _items;
  final _started = DateTime.now();
  final _done = <String>[];
  final _scores = <String, int>{};
  int _index = 0;
  Timer? _timer;
  int _remaining = 0;

  @override
  void initState() {
    super.initState();
    final plan = ref.read(planProvider)!;
    _items = plan.forWeekday(DateTime.now().weekday).all;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  PlannedExercise get _current => _items[_index];

  void _startTimer(int seconds) {
    _timer?.cancel();
    setState(() => _remaining = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remaining <= 1) {
        t.cancel();
        setState(() => _remaining = 0);
      } else {
        setState(() => _remaining--);
      }
    });
  }

  Future<void> _next({bool skipped = false}) async {
    _timer?.cancel();
    if (!skipped) _done.add(_current.exercise.id);
    if (_index < _items.length - 1) {
      setState(() {
        _index++;
        _remaining = 0;
      });
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    if (_done.isNotEmpty) {
      await ref.read(workoutLogProvider.notifier).add(
        WorkoutLog(
          id: uuid.v4(),
          date: DateTime.now(),
          exerciseIds: _done,
          minutes: DateTime.now().difference(_started).inMinutes,
          formScores: _scores,
        ),
      );
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.celebration, size: 40),
        title: const Text('Session complete!'),
        content: Text('You did ${_done.length} of ${_items.length} exercises. Great job showing up today.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
      ),
    );
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Session')),
        body: const Center(child: Text('Nothing planned today. Enjoy your rest!')),
      );
    }
    final item = _current;
    final e = item.exercise;
    final text = Theme.of(context).textTheme;
    final seconds = item.seconds ?? e.seconds;

    return Scaffold(
      appBar: AppBar(title: Text('${_index + 1} of ${_items.length}')),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (_index + 1) / _items.length),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(e.name, style: text.headlineMedium),
                  Text(item.dose, style: text.titleMedium),
                  const SizedBox(height: 12),
                  if (hasDemo(e.id)) ...[
                    ExerciseDemo(key: ValueKey(e.id), exerciseId: e.id, height: 200),
                    const SizedBox(height: 12),
                  ],
                  for (final s in e.steps)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [const Text('•  '), Expanded(child: Text(s, style: text.bodyLarge))],
                      ),
                    ),
                  if (seconds != null) ...[
                    const SizedBox(height: 24),
                    Center(
                      child: Text(
                        _remaining > 0 ? '$_remaining' : '${seconds}s',
                        style: text.displayLarge,
                      ),
                    ),
                    Center(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.timer_outlined),
                        label: const Text('Start timer'),
                        onPressed: () => _startTimer(seconds),
                      ),
                    ),
                  ],
                  if (_scores[e.id] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text('Form score: ${_scores[e.id]}%', style: text.titleMedium),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                spacing: 8,
                children: [
                  if (e.formCheck != null)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.videocam_outlined),
                        label: const Text('Do it with camera form check'),
                        onPressed: () async {
                          final score = await context.push<int>('/form-check/${e.id}');
                          if (score != null) setState(() => _scores[e.id] = score);
                        },
                      ),
                    ),
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: OutlinedButton(onPressed: () => _next(skipped: true), child: const Text('Skip')),
                      ),
                      Expanded(
                        flex: 2,
                        child: FilledButton(onPressed: _next, child: const Text('Done')),
                      ),
                    ],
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
