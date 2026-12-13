import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/sms.dart';
import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/motion.dart';
import '../../state/providers.dart';

/// Counts reps with the phone in a front trouser pocket. Pops with the count, or null if cancelled.
/// With [seconds], counts for that long (fitness check) and then stops by itself.
class PocketCountScreen extends StatefulWidget {
  const PocketCountScreen({super.key, required this.exerciseId, this.seconds});
  final String exerciseId;
  final int? seconds;

  @override
  State<PocketCountScreen> createState() => _PocketCountScreenState();
}

class _PocketCountScreenState extends State<PocketCountScreen> {
  late final PocketRepCounter _counter = PocketRepCounter(pocketMoves[widget.exerciseId]!);
  final _tts = FlutterTts();
  StreamSubscription<AccelerometerEvent>? _sub;
  Timer? _clock;
  int _countdown = 0;
  DateTime? _endsAt;
  bool _running = false;
  bool _noSensor = false;

  String get _name => exercisesById[widget.exerciseId]?.name ?? 'this move';

  Future<void> _start() async {
    setState(() => _countdown = 5);
    _clock = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_countdown > 1) {
        setState(() => _countdown--);
        quietly(_tts.speak('$_countdown'));
        return;
      }
      t.cancel();
      setState(() {
        _countdown = 0;
        _running = true;
      });
      quietly(_tts.speak(pocketMoves[widget.exerciseId]!.startSitting ? 'Sit still' : 'Stand still'));
      _listen();
    });
    quietly(_tts.speak('Put the phone in your front pocket. Starting in 5'));
  }

  void _listen() {
    _sub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
      (e) {
        final wasReady = _counter.ready;
        if (_counter.add(e.x, e.y, e.z, DateTime.now())) {
          HapticFeedback.lightImpact();
          quietly(_tts.speak('${_counter.reps}'));
        }
        if (!wasReady && _counter.ready) {
          quietly(_tts.speak('Go'));
          if (widget.seconds case final s?) _endsAt = DateTime.now().add(Duration(seconds: s));
        }
        if (_endsAt != null && DateTime.now().isAfter(_endsAt!)) {
          quietly(_tts.speak('Stop'));
          _finish();
          return;
        }
        if (mounted) setState(() {});
      },
      onError: (_) => setState(() => _noSensor = true),
      cancelOnError: true,
    );
  }

  void _finish() {
    _sub?.cancel();
    _sub = null;
    if (mounted) setState(() => _running = false);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _clock?.cancel();
    quietly(_tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final move = pocketMoves[widget.exerciseId]!;
    final done = !_running && _counter.ready;
    return Scaffold(
      appBar: AppBar(title: Text('Count $_name')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_noSensor)
              Text('This phone\'s motion sensor isn\'t available. Count by hand instead.', style: text.bodyLarge)
            else if (!_running && !done && _countdown == 0) ...[
              Text('How it works', style: text.titleLarge),
              const SizedBox(height: 8),
              Text(
                '1. Put the phone in a front trouser pocket, screen toward your leg.\n'
                '2. ${move.startSitting ? 'Sit' : 'Stand'} still for a moment when it says so.\n'
                '3. Do your reps. It counts out loud.\n'
                '${move.perLegLift ? '4. It feels the pocket leg and doubles it for both legs.\n' : ''}'
                'The count is an estimate: fix it afterwards if it missed one.',
                style: text.bodyLarge,
              ),
            ] else
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _countdown > 0 ? '$_countdown' : '${_counter.reps}',
                        style: text.displayLarge?.copyWith(fontSize: 120),
                        semanticsLabel: _countdown > 0 ? 'Starting in $_countdown' : '${_counter.reps} reps',
                      ),
                      Text(
                        _countdown > 0
                            ? 'Get ready'
                            : !_counter.ready
                            ? 'Hold still...'
                            : done
                            ? 'Done'
                            : _endsAt != null
                            ? '${_endsAt!.difference(DateTime.now()).inSeconds.clamp(0, 999)} s left'
                            : 'reps',
                        style: text.titleLarge,
                      ),
                    ],
                  ),
                ),
              ),
            if (!_running && !done && _countdown == 0) const Spacer(),
            if (!_running && !done && _countdown == 0 && !_noSensor)
              FilledButton(onPressed: _start, child: const Text('Start')),
            if (_running && widget.seconds == null) FilledButton(onPressed: _finish, child: const Text('Stop')),
            if (done) ...[
              FilledButton(onPressed: () => Navigator.pop(context, _counter.reps), child: Text('Use ${_counter.reps}')),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Balance sway test: hold the phone flat against your chest and stand still for 30 seconds.
class SwayTestScreen extends ConsumerStatefulWidget {
  const SwayTestScreen({super.key});

  @override
  ConsumerState<SwayTestScreen> createState() => _SwayTestScreenState();
}

class _SwayTestScreenState extends ConsumerState<SwayTestScreen> {
  static const _seconds = 30;
  SwayStance _stance = SwayStance.feetTogether;
  SwayMeter? _meter;
  StreamSubscription<UserAccelerometerEvent>? _sub;
  DateTime? _endsAt;
  final _tts = FlutterTts();
  Timer? _ui;
  String? _result;

  Future<void> _start() async {
    _result = null;
    quietly(_tts.speak('Hold the phone flat on your chest. ${_stance.label}. Starting in 3, 2, 1.'));
    await Future<void>.delayed(const Duration(seconds: 5));
    if (!mounted) return;
    final m = SwayMeter();
    setState(() {
      _meter = m;
      _endsAt = DateTime.now().add(const Duration(seconds: _seconds));
    });
    quietly(_tts.speak('Go'));
    _sub = userAccelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
      m.add(e.x, e.y, e.z, DateTime.now());
      if (m.stopped || DateTime.now().isAfter(_endsAt!)) _finish();
    });
    _ui = Timer.periodic(const Duration(milliseconds: 500), (_) => mounted ? setState(() {}) : null);
  }

  Future<void> _finish() async {
    final m = _meter;
    _sub?.cancel();
    _sub = null;
    _ui?.cancel();
    if (m == null) return;
    quietly(_tts.speak('Stop'));
    final score = m.score;
    final held = m.heldSeconds;
    final name = _stance.measurement;
    final all = ref.read(measurementsProvider).where((x) => x.name == name).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    String result;
    if (score == null) {
      result = 'Too short to measure. Try again, holding the phone still against your chest.';
    } else if (held != null) {
      result =
          'You held for ${held.toStringAsFixed(0)} seconds before stepping. Sway score not saved: '
          'try an easier stance next time.';
      await ref
          .read(measurementsProvider.notifier)
          .add(
            Measurement(
              id: uuid.v4(),
              date: DateTime.now(),
              name: '${_stance.label}: seconds held',
              value: held,
              unit: 'seconds',
            ),
          );
    } else {
      result = 'Sway score $score (lower is steadier). ${swayChange(score, all.lastOrNull?.value.round())}';
      await ref
          .read(measurementsProvider.notifier)
          .add(
            Measurement(id: uuid.v4(), date: DateTime.now(), name: name, value: score.toDouble(), unit: 'sway points'),
          );
    }
    if (mounted) {
      setState(() {
        _meter = null;
        _result = result;
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ui?.cancel();
    quietly(_tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final running = _meter != null;
    final p = ref.watch(activeProfileProvider);
    final careful = p != null && (p.age >= 65 || p.conditionIds.contains('balance'));
    return Scaffold(
      appBar: AppBar(title: const Text('Balance sway test')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!running) ...[
            Text(
              'Stand next to a wall or kitchen counter you can grab. Hold the phone flat against the middle of your '
              'chest with both hands and stay as still as you can for 30 seconds. If you step or put a foot down, '
              'the test stops: that\'s fine.',
              style: text.bodyLarge,
            ),
            if (careful) ...[
              const SizedBox(height: 8),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Have someone stand next to you for this test.'),
                ),
              ),
            ],
            const SizedBox(height: 16),
            RadioGroup<SwayStance>(
              groupValue: _stance,
              onChanged: (v) => setState(() => _stance = v!),
              child: Column(
                children: [
                  for (final s in SwayStance.values)
                    RadioListTile<SwayStance>(
                      value: s,
                      title: Text(s.label),
                      subtitle: s == SwayStance.oneLeg
                          ? const Text('Only if feet together and heel-to-toe feel easy')
                          : null,
                    ),
                ],
              ),
            ),
            if (_result != null) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_result!, style: text.titleMedium),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _start, child: Text(_result == null ? 'Start' : 'Do it again')),
            const SizedBox(height: 12),
            Text(
              'The score is an estimate from the phone\'s motion sensor, useful for your own trend over weeks. '
              'It is not a medical test. Results are saved with your measurements.',
              style: text.bodyMedium,
            ),
          ] else
            Column(
              children: [
                const SizedBox(height: 48),
                Text(
                  '${_endsAt!.difference(DateTime.now()).inSeconds.clamp(0, _seconds)}',
                  style: text.displayLarge?.copyWith(fontSize: 120),
                ),
                Text('Stay still', style: text.titleLarge),
                const SizedBox(height: 32),
                OutlinedButton(onPressed: _finish, child: const Text('Stop')),
              ],
            ),
        ],
      ),
    );
  }
}

/// Push-ups counted by touching the screen with your nose or chin at the bottom of each one.
/// Pops with the count, or null if cancelled.
class NoseTapScreen extends StatefulWidget {
  const NoseTapScreen({super.key});

  @override
  State<NoseTapScreen> createState() => _NoseTapScreenState();
}

class _NoseTapScreenState extends State<NoseTapScreen> {
  int _count = 0;
  DateTime? _last;
  final _tts = FlutterTts();

  void _tap() {
    final now = DateTime.now();
    if (_last != null && now.difference(_last!) < const Duration(milliseconds: 600)) return;
    _last = now;
    HapticFeedback.mediumImpact();
    setState(() => _count++);
    quietly(_tts.speak('$_count'));
  }

  @override
  void dispose() {
    quietly(_tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Nose-tap push-ups')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Put the phone on the floor under your face. Touch the circle with your nose or chin at the bottom of '
              'each push-up. Wipe the screen afterwards!',
              style: text.bodyLarge,
            ),
          ),
          Expanded(
            child: Center(
              child: Semantics(
                button: true,
                label: 'Tap to count. $_count so far',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => _tap(),
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text('$_count', style: text.displayLarge?.copyWith(color: scheme.onPrimaryContainer)),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                ),
                Expanded(
                  flex: 2,
                  child: FilledButton(onPressed: () => Navigator.pop(context, _count), child: Text('Use $_count')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Push-up moves that can be counted with nose taps.
const noseTapMoves = {'pushup', 'knee_pushup', 'incline_pushup', 'decline_pushup', 'band_pushup'};

/// The kind of motion counting a move supports, if any.
bool canCountWithPocket(Exercise e) => pocketMoves.containsKey(e.id);
