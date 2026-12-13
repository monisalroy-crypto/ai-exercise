import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sms.dart';
import '../../domain/fitness_check.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../motion/motion_screens.dart';

String _fmt(double v, FitnessTest t) =>
    t.unit == 'seconds' ? '${v.toStringAsFixed(1)} s' : '${v % 1 == 0 ? v.toInt() : v.toStringAsFixed(1)} ${t.unit}';

/// Six simple tests, repeated about every 3 months, to see your own trend.
class FitnessCheckScreen extends ConsumerWidget {
  const FitnessCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(measurementsProvider);
    final next = nextFitnessCheck(all);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Fitness check')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Six short tests of strength, stamina, flexibility and balance, from the Senior Fitness Test. Do them '
            'every 3 months and compare with yourself. You need a sturdy chair, a tape measure and, for one test, '
            'a small weight. Skip any test that hurts or feels unsafe.',
            style: text.bodyLarge,
          ),
          if (next != null) ...[
            const SizedBox(height: 8),
            Text(
              next.isAfter(DateTime.now())
                  ? 'Next check: ${DateFormat.yMMMd().format(next)}'
                  : 'Time for your next check',
              style: text.titleMedium,
            ),
          ],
          const SizedBox(height: 8),
          for (final t in fitnessTests)
            Builder(
              builder: (context) {
                final (last, before) = latestTwo(all, t);
                return Card(
                  margin: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    title: Text(t.name[0].toUpperCase() + t.name.substring(1)),
                    subtitle: Text(
                      last == null
                          ? t.measures
                          : '${t.measures}. Last: ${_fmt(last.value, t)} '
                                '(${DateFormat.MMMd().format(last.date)}). '
                                '${before == null ? '' : fitnessChange(t, last.value, before.value)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FitnessTestScreen(test: t))),
                  ),
                );
              },
            ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.accessibility_new),
              title: const Text('Balance sway test'),
              subtitle: const Text('Hold the phone to your chest and stand still for 30 seconds'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SwayTestScreen())),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Results are saved with your measurements and go in the report for your doctor or physio. The app shows '
            'your own changes, not scores against other people. It is not a medical assessment.',
            style: text.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class FitnessTestScreen extends ConsumerStatefulWidget {
  const FitnessTestScreen({super.key, required this.test});
  final FitnessTest test;

  @override
  ConsumerState<FitnessTestScreen> createState() => _FitnessTestScreenState();
}

class _FitnessTestScreenState extends ConsumerState<FitnessTestScreen> {
  final _value = TextEditingController();
  final _tts = FlutterTts();
  Timer? _timer;
  DateTime? _startedAt;
  DateTime? _endsAt;
  bool _negative = false;
  String? _saved;

  FitnessTest get t => widget.test;

  void _startTimer() {
    quietly(_tts.speak('Ready. Go!'));
    HapticFeedback.heavyImpact();
    setState(() {
      _startedAt = DateTime.now();
      _endsAt = t.seconds == null ? null : _startedAt!.add(Duration(seconds: t.seconds!));
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      if (_endsAt != null && DateTime.now().isAfter(_endsAt!)) {
        _timer?.cancel();
        quietly(_tts.speak('Stop'));
        HapticFeedback.heavyImpact();
        setState(() {
          _startedAt = null;
          _endsAt = null;
        });
        return;
      }
      setState(() {});
    });
  }

  void _stopStopwatch() {
    final s = _startedAt;
    _timer?.cancel();
    if (s == null) return;
    final secs = DateTime.now().difference(s).inMilliseconds / 1000;
    setState(() {
      _startedAt = null;
      _value.text = secs.toStringAsFixed(1);
    });
  }

  Future<void> _pocket() async {
    final n = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => PocketCountScreen(exerciseId: t.pocketMoveId!, seconds: t.seconds),
      ),
    );
    if (n == null) return;
    // The step test counts right-knee lifts; the pocket counter gives both legs.
    _value.text = '${t.id == 'step_2min' ? (n / 2).round() : n}';
    setState(() {});
  }

  Future<void> _save() async {
    var v = double.tryParse(_value.text.replaceAll(',', '.').trim());
    if (v == null) return;
    if (t.canBeNegative && _negative) v = -v.abs();
    final (last, _) = latestTwo(ref.read(measurementsProvider), t);
    await ref
        .read(measurementsProvider.notifier)
        .add(Measurement(id: uuid.v4(), date: DateTime.now(), name: t.measurement, value: v, unit: t.unit));
    setState(() => _saved = 'Saved: ${_fmt(v!, t)}. ${fitnessChange(t, v, last?.value)}');
  }

  @override
  void dispose() {
    _timer?.cancel();
    quietly(_tts.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final running = _startedAt != null;
    return Scaffold(
      appBar: AppBar(title: Text(t.name[0].toUpperCase() + t.name.substring(1))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(t.measures, style: text.titleMedium),
          const SizedBox(height: 8),
          for (final (i, s) in t.steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${i + 1}. $s', style: text.bodyLarge),
            ),
          if (t.safety != null)
            Card(
              color: scheme.secondaryContainer,
              child: ListTile(leading: const Icon(Icons.health_and_safety_outlined), title: Text(t.safety!)),
            ),
          const SizedBox(height: 16),
          if (t.seconds != null || t.stopwatch)
            Center(
              child: Text(
                running
                    ? (_endsAt != null
                          ? '${_endsAt!.difference(DateTime.now()).inSeconds + 1}'
                          : (DateTime.now().difference(_startedAt!).inMilliseconds / 1000).toStringAsFixed(1))
                    : (t.seconds != null ? '${t.seconds}' : '0.0'),
                style: text.displayLarge,
              ),
            ),
          if (t.seconds != null && !running) ...[
            FilledButton.tonal(onPressed: _startTimer, child: Text('Start the ${t.seconds}-second timer')),
            if (t.pocketMoveId != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.phone_android),
                label: const Text('Count with the phone in my pocket'),
                onPressed: _pocket,
              ),
            ],
          ],
          if (t.stopwatch)
            FilledButton.tonal(
              onPressed: running ? _stopStopwatch : _startTimer,
              child: Text(running ? 'Stop' : 'Start the stopwatch'),
            ),
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              if (t.canBeNegative)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Gap -')),
                    ButtonSegment(value: false, label: Text('Past +')),
                  ],
                  selected: {_negative},
                  onSelectionChanged: (s) => setState(() => _negative = s.first),
                ),
              Expanded(
                child: TextField(
                  controller: _value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Result', suffixText: t.unit),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('Save result')),
          if (_saved != null) ...[const SizedBox(height: 12), Text(_saved!, style: text.titleMedium)],
        ],
      ),
    );
  }
}
