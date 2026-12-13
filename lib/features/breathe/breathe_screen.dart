import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/health_service.dart';
import '../../state/providers.dart';

/// Slow breathing: about 5 to 6 breaths a minute, longer out-breath to settle. For hard days, before sleep,
/// or to cool down after a workout.
class BreatheScreen extends ConsumerStatefulWidget {
  const BreatheScreen({super.key, this.windDown = false});

  /// Wind-down version: slower and longer, for bedtime.
  final bool windDown;

  @override
  ConsumerState<BreatheScreen> createState() => _BreatheScreenState();
}

class _BreatheScreenState extends ConsumerState<BreatheScreen> with SingleTickerProviderStateMixin {
  late final int _inSec = widget.windDown ? 4 : 4;
  late final int _outSec = widget.windDown ? 8 : 6;
  late int _minutes = widget.windDown ? 5 : 2;
  late final AnimationController _c = AnimationController(vsync: this);
  Timer? _timer;
  DateTime? _ends;
  bool _breathingIn = true;

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  DateTime? _began;

  void _start() {
    _began = DateTime.now();
    _ends = _began!.add(Duration(minutes: _minutes));
    _cycle();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (DateTime.now().isAfter(_ends!)) _stop(done: true);
      setState(() {});
    });
    setState(() {});
  }

  Future<void> _cycle() async {
    while (mounted && _ends != null) {
      setState(() => _breathingIn = true);
      HapticFeedback.lightImpact();
      await _c.animateTo(
        1,
        duration: Duration(seconds: _inSec),
        curve: Curves.easeInOut,
      );
      if (!mounted || _ends == null) return;
      setState(() => _breathingIn = false);
      HapticFeedback.selectionClick();
      await _c.animateTo(
        0,
        duration: Duration(seconds: _outSec),
        curve: Curves.easeInOut,
      );
    }
  }

  void _stop({bool done = false}) {
    _timer?.cancel();
    _ends = null;
    _c.stop();
    setState(() {});
    final began = _began;
    _began = null;
    // Saved to Health Connect as mindfulness when the watch link is on (adults, the phone owner).
    if (began != null && DateTime.now().difference(began) >= const Duration(minutes: 1)) {
      if (healthConnectAllowed(ref.read(activeProfileProvider), ref.read(settingsProvider).healthProfileId)) {
        HealthService.instance.writeMindfulness(began, DateTime.now());
      }
    }
    if (done && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Well done. Notice how you feel.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final running = _ends != null;
    final left = running ? _ends!.difference(DateTime.now()) : Duration(minutes: _minutes);
    return Scaffold(
      appBar: AppBar(title: Text(widget.windDown ? 'Wind down' : 'Slow breathing')),
      body: SafeArea(
        // Fills the screen normally, and scrolls when big text makes it taller than the screen.
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 40),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    Text(
                      widget.windDown
                          ? 'Lie or sit comfortably. Breathe in through your nose for $_inSec, out slowly for $_outSec.'
                          : 'Sit tall and relaxed. Breathe in for $_inSec, out for $_outSec. Let your shoulders drop.',
                      style: text.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    Expanded(
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 280),
                        alignment: Alignment.center,
                        child: AnimatedBuilder(
                          animation: _c,
                          builder: (context, _) => Semantics(
                            liveRegion: true,
                            label: running ? (_breathingIn ? 'Breathe in' : 'Breathe out') : 'Ready',
                            child: Container(
                              width: 140 + 120 * _c.value,
                              height: 140 + 120 * _c.value,
                              decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                              alignment: Alignment.center,
                              child: Text(
                                running ? (_breathingIn ? 'Breathe in' : 'Breathe out') : 'Ready',
                                style: text.titleLarge?.copyWith(color: scheme.onPrimaryContainer),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                      style: text.headlineMedium,
                    ),
                    if (!running)
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 1, label: Text('1 min')),
                          ButtonSegment(value: 2, label: Text('2 min')),
                          ButtonSegment(value: 5, label: Text('5 min')),
                        ],
                        selected: {_minutes},
                        onSelectionChanged: (s) => setState(() => _minutes = s.first),
                      ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: running
                          ? OutlinedButton(onPressed: _stop, child: const Text('Stop'))
                          : FilledButton(onPressed: _start, child: const Text('Start')),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Feel dizzy or tingly? Breathe normally for a while. Not a treatment for anxiety or panic.',
                      style: text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
