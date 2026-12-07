import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../library/exercise_media.dart';

/// 1 to 3 minute "exercise snacks" that count toward your goals.
class Snack {
  const Snack(this.id, this.title, this.how, this.seconds, {this.exerciseId});
  final String id;
  final String title;
  final String how;
  final int seconds;
  final String? exerciseId;
}

const snacks = <Snack>[
  Snack(
    'stairs',
    'Stair climb',
    'Walk up and down a flight of stairs at a brisk pace. Hold the rail.',
    60,
    exerciseId: 'step_up',
  ),
  Snack(
    'walk',
    'Brisk walk',
    'Walk quickly, around the house or outside, swinging your arms.',
    120,
    exerciseId: 'march',
  ),
  Snack(
    'sts',
    'Sit-to-stands',
    'Stand up from a chair and sit back down, steadily, as many times as is comfortable.',
    60,
    exerciseId: 'sit_to_stand',
  ),
  Snack('march', 'March on the spot', 'Lift your knees and swing your arms.', 60, exerciseId: 'march'),
];

class SnackScreen extends ConsumerStatefulWidget {
  const SnackScreen({super.key, required this.snack});
  final Snack snack;

  @override
  ConsumerState<SnackScreen> createState() => _SnackScreenState();
}

class _SnackScreenState extends ConsumerState<SnackScreen> {
  DateTime? _ends;
  Timer? _t;
  bool _finished = false;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() => _ends = DateTime.now().add(Duration(seconds: widget.snack.seconds)));
    _t = Timer.periodic(const Duration(milliseconds: 300), (t) {
      if (!mounted) return;
      if (DateTime.now().isAfter(_ends!)) {
        t.cancel();
        HapticFeedback.mediumImpact();
        SystemSound.play(SystemSoundType.alert);
        setState(() => _finished = true);
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _save() async {
    final ex = widget.snack.exerciseId;
    await ref
        .read(workoutLogProvider.notifier)
        .add(
          WorkoutLog(
            id: uuid.v4(),
            date: DateTime.now(),
            exerciseIds: [if (ex != null && exercisesById[ex] != null) ex],
            minutes: (widget.snack.seconds / 60).ceil(),
          ),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved. Every bit counts.')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snack;
    final text = Theme.of(context).textTheme;
    final left = _ends == null ? s.seconds : _ends!.difference(DateTime.now()).inSeconds.clamp(0, s.seconds);
    return Scaffold(
      appBar: AppBar(title: Text(s.title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (s.exerciseId != null && hasMedia(s.exerciseId!)) ExerciseMedia(exerciseId: s.exerciseId!),
          const SizedBox(height: 16),
          Text(s.how, style: text.bodyLarge),
          const SizedBox(height: 24),
          Center(
            child: Text(
              _finished ? 'Done!' : '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
              style: text.displayLarge,
            ),
          ),
          const SizedBox(height: 24),
          if (_ends == null)
            FilledButton.icon(icon: const Icon(Icons.play_arrow_rounded), label: const Text('Start'), onPressed: _start)
          else
            FilledButton(onPressed: _save, child: Text(_finished ? 'Save' : 'Finish early and save')),
        ],
      ),
    );
  }
}
