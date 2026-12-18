import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sms.dart' show quietly;
import '../../domain/micro_workouts.dart';
import '../../domain/models.dart';
import '../../domain/plan_builder.dart';
import '../../state/providers.dart';
import '../../state/scroll_swap_provider.dart';
import '../library/exercise_media.dart';
import '../safety/safety_widgets.dart';

/// Runs a 60 to 120 second micro workout: each move on a timer, one after another, so nothing needs tapping once
/// it has started. Opened with one tap from Today, the home-screen widget, the Quick Settings tile, a scroll-break
/// nudge or a swap-moment reminder ([from]).
class MicroWorkoutScreen extends ConsumerStatefulWidget {
  const MicroWorkoutScreen({super.key, required this.workout, this.from});
  final MicroWorkout workout;

  /// Where it was opened from: nudge, moment, widget, tile or null (inside the app).
  final String? from;

  @override
  ConsumerState<MicroWorkoutScreen> createState() => _MicroWorkoutScreenState();
}

class _MicroWorkoutScreenState extends ConsumerState<MicroWorkoutScreen> {
  late final List<MicroMove> _moves;
  final _tts = FlutterTts();
  Timer? _timer;
  int _index = 0;
  bool _started = false;
  bool _paused = false;
  int _left = 0;
  bool _finished = false;
  bool _saved = false;

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    final p = ref.read(activeProfileProvider);
    _moves = p == null ? const [] : microMovesFor(widget.workout, suitsPerson(p));
    if (_moves.isNotEmpty) _left = _moves.first.seconds;
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_android) quietly(_tts.stop());
    super.dispose();
  }

  void _say(String words) {
    if (!_android || !ref.read(settingsProvider).voiceCues) return;
    quietly(_tts.setSpeechRate(0.5).then((_) => _tts.speak(words)));
  }

  void _start() {
    _started = true;
    _beginMove(0);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _beginMove(int i) {
    final m = _moves[i];
    setState(() {
      _index = i;
      _left = m.seconds;
    });
    _say(i == 0 ? '${m.exercise.name}. ${m.seconds} seconds.' : 'Next: ${m.exercise.name}.');
  }

  void _tick() {
    if (!mounted || _paused || _finished) return;
    if (_left > 1) {
      setState(() => _left--);
      return;
    }
    _next();
  }

  /// Moves on to the next move, or finishes and saves after the last one.
  void _next() {
    HapticFeedback.mediumImpact();
    if (_index + 1 < _moves.length) {
      _beginMove(_index + 1);
    } else {
      _timer?.cancel();
      SystemSound.play(SystemSoundType.alert);
      _say('Done. Well done.');
      setState(() {
        _left = 0;
        _finished = true;
      });
      _save();
    }
  }

  void _togglePause() => setState(() => _paused = !_paused);

  /// Saves the moves done so far. Called once, when the routine ends or the person stops early.
  Future<void> _save() async {
    if (_saved) return;
    _saved = true;
    final doneCount = _finished ? _moves.length : _index;
    if (doneCount == 0) return;
    final done = _moves.take(doneCount).toList();
    final seconds = done.fold<int>(0, (a, m) => a + m.seconds);
    await ref
        .read(workoutLogProvider.notifier)
        .add(
          WorkoutLog(
            id: uuid.v4(),
            date: DateTime.now(),
            exerciseIds: [for (final m in done) m.exercise.id],
            minutes: (seconds / 60).ceil(),
          ),
        );
    if (widget.from != null) await ref.read(scrollSwapProvider.notifier).addSwap();
  }

  Future<void> _stopEarly() async {
    _timer?.cancel();
    await _save();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.workout;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final total = _moves.fold<int>(0, (a, m) => a + m.seconds);
    final started = _started;

    return PopScope(
      canPop: !started || _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stopEarly();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(started && !_finished ? '${_index + 1} of ${_moves.length}' : w.title),
          actions: [
            IconButton(
              tooltip: 'Stop and get help',
              icon: Icon(Icons.health_and_safety_outlined, color: scheme.error),
              onPressed: () async {
                // Pause while the sheet is open; "Carry on" restarts the move.
                if (started && !_finished && !_paused) _togglePause();
                final reported = await showGetHelp(context, ref);
                if (reported && context.mounted) await _stopEarly();
              },
            ),
          ],
        ),
        body: SafeArea(
          child: _moves.length < 3
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text('This quick move doesn\'t suit your settings', style: text.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      'Some of its moves don\'t fit your health answers or seated-only setting. Try the sofa moves, '
                      'or your plan for today.',
                      style: text.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () => context.pushReplacement('/micro/seated${_fromQuery()}'),
                      child: const Text('Try the sofa moves'),
                    ),
                  ],
                )
              : _finished
              ? _Done(workout: w, moves: _moves, onClose: () => context.pop())
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (!started) ...[
                      Text(w.blurb, style: text.bodyLarge),
                      const SizedBox(height: 4),
                      Text(
                        '${_moves.length} moves, ${microLengthLabel(total)}. Move gently and stop if anything hurts.',
                        style: text.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(_moves[_index].exercise.name, style: text.headlineMedium),
                    const SizedBox(height: 8),
                    if (hasMedia(_moves[_index].exercise.id))
                      ExerciseMedia(
                        key: ValueKey(_moves[_index].exercise.id),
                        exerciseId: _moves[_index].exercise.id,
                        height: 200,
                      ),
                    const SizedBox(height: 12),
                    if (_moves[_index].exercise.steps.isNotEmpty)
                      Text(_moves[_index].exercise.steps.first, style: text.bodyLarge),
                    const SizedBox(height: 16),
                    Center(
                      child: Semantics(
                        liveRegion: true,
                        label: '$_left seconds left',
                        child: ExcludeSemantics(child: Text('$_left', style: text.displayLarge)),
                      ),
                    ),
                    if (started && _index + 1 < _moves.length)
                      Center(child: Text('Next: ${_moves[_index + 1].exercise.name}', style: text.bodyLarge)),
                    const SizedBox(height: 20),
                    if (!started)
                      FilledButton.icon(
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Start'),
                        onPressed: _start,
                      )
                    else ...[
                      FilledButton.icon(
                        icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                        label: Text(_paused ? 'Carry on' : 'Pause'),
                        onPressed: _togglePause,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(onPressed: _next, child: const Text('Skip this move')),
                          OutlinedButton(onPressed: _stopEarly, child: const Text('Stop and save')),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  String _fromQuery() => widget.from == null ? '' : '?from=${widget.from}';
}

class _Done extends ConsumerWidget {
  const _Done({required this.workout, required this.moves, required this.onClose});
  final MicroWorkout workout;
  final List<MicroMove> moves;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final swaps = ref.watch(scrollSwapProvider).swapsThisWeek(DateTime.now());
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Icon(Icons.check_circle_outline, size: 64, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 12),
        Text('Done!', style: text.headlineMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          'Saved to your activity. Short moves through the day add up.',
          style: text.bodyLarge,
          textAlign: TextAlign.center,
        ),
        if (swaps > 0) ...[
          const SizedBox(height: 8),
          Text(
            '$swaps scroll swap${swaps == 1 ? '' : 's'} this week.',
            style: text.titleMedium,
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: onClose, child: const Text('Close')),
      ],
    );
  }
}
