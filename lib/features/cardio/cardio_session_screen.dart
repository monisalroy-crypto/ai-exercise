import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/location_tracker.dart';
import '../../core/walk_beat.dart';
import '../../core/notifications.dart';
import '../../domain/cardio.dart';
import '../../domain/models.dart';
import '../../domain/recovery_rules.dart' show pacingMaxMinutes;
import '../../domain/safety.dart';
import '../../state/extra_providers.dart';
import '../../state/providers.dart';
import '../alone/alone_screens.dart';
import '../safety/recovery_widgets.dart' show showDiabetesCheck;
import '../safety/safety_widgets.dart';

/// A timed walk, run, ride or indoor cardio session with spoken cues, and distance if GPS is on.
class CardioSessionScreen extends ConsumerStatefulWidget {
  const CardioSessionScreen({super.key, this.planId, this.week, this.session, this.free});

  final String? planId;
  final int? week;
  final int? session;

  /// 'walk', 'run' or 'cycle' for an open session with no plan.
  final String? free;

  @override
  ConsumerState<CardioSessionScreen> createState() => _CardioSessionScreenState();
}

class _CardioSessionScreenState extends ConsumerState<CardioSessionScreen> {
  final _tts = FlutterTts();
  Timer? _ticker;
  LocationTracker? _gps;
  String? _gpsProblem;

  CardioPlan? _plan;
  CardioSession? _sessionPlan;
  CardioKind _kind = CardioKind.walk;

  DateTime? _startedAt;
  DateTime? _pausedAt;
  Duration _pausedTotal = Duration.zero;
  int _part = 0;
  DateTime? _partEnds;
  bool _voiceOn = true;
  // Steps a minute for the walking click, or null for no click.
  int? _beat;
  final _walkBeat = WalkBeat();
  bool _finishing = false;

  bool get _free => widget.free != null;
  bool get _running => _startedAt != null;
  List<CardioPart> get _parts => _sessionPlan?.parts ?? const [];

  @override
  void initState() {
    super.initState();
    _alone = ref.read(aloneGuardProvider.notifier);
    if (widget.planId case final id?) {
      _plan = cardioPlanById(id);
      final w = (widget.week ?? 1) - 1;
      final s = (widget.session ?? 1) - 1;
      if (_plan != null && w >= 0 && w < _plan!.weeks.length && s >= 0 && s < _plan!.weeks[w].length) {
        _sessionPlan = _plan!.weeks[w][s];
        _kind = _plan!.kind;
      }
    } else {
      _kind = switch (widget.free) {
        'run' => CardioKind.run,
        'cycle' => CardioKind.cycle,
        _ => CardioKind.walk,
      };
    }
  }

  // Read up front: dispose() needs it, and ref can't be used once the screen is closing.
  late final AloneGuard _alone;

  @override
  void dispose() {
    Reminders.instance.cancelId(Reminders.progressId);
    _alone.stopLater();
    _ticker?.cancel();
    _gps?.stop();
    _tts.stop();
    _walkBeat.stop();
    super.dispose();
  }

  bool get _outdoor => _free || (_plan?.outdoor ?? false);

  Future<void> _say(String words) async {
    if (!_voiceOn) return;
    try {
      await _tts.setSpeechRate(0.5);
      await _tts.speak(words);
    } catch (_) {}
  }

  Future<void> _start() async {
    final p = ref.read(activeProfileProvider);
    if (p == null) return;
    if (p.conditionIds.contains('diabetes')) {
      final go = await showDiabetesCheck(context);
      if (!go || !mounted) return;
    }
    if (ref.read(pacingProvider).on && _sessionPlan != null) {
      _sessionPlan = capSession(_sessionPlan!, pacingMaxMinutes);
    }
    if (_outdoor && p.age >= 13 && ref.read(gpsOnProvider)) {
      _gps = LocationTracker(maxSpeedMs: _kind == CardioKind.cycle ? 22 : 12);
      _gpsProblem = await _gps!.start(() {
        if (mounted) setState(() {});
      });
      if (_gpsProblem != null) _gps = null;
    }
    if (!mounted) return;
    setState(() {
      _startedAt = DateTime.now();
      _alone.start(
        expected: Duration(seconds: _sessionPlan?.seconds ?? 60 * 60),
        what: aloneWhat('cardio'),
      );
      if (_parts.isNotEmpty) _partEnds = _startedAt!.add(Duration(seconds: _parts.first.seconds));
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
    if (_kind == CardioKind.walk && _beat != null) _walkBeat.start(_beat!);
    _say(_parts.isNotEmpty ? _parts.first.label : 'Go! Tap finish when you\'re done.');
  }

  void _tick() {
    if (!mounted || _pausedAt != null || _finishing) return;
    final ends = _partEnds;
    if (ends != null && DateTime.now().isAfter(ends)) _nextPart();
    _showProgress();
    setState(() {});
  }

  int? _shownPart;

  /// Lock-screen notification with the current part and its countdown, so the phone can stay in a pocket.
  void _showProgress() {
    if (_parts.isEmpty || _shownPart == _part) return;
    _shownPart = _part;
    Reminders.instance.workoutProgress(
      title: _parts[_part].label,
      body: 'Part ${_part + 1} of ${_parts.length}',
      done: _part,
      total: _parts.length,
      countdownTo: _partEnds,
    );
  }

  void _nextPart() {
    if (_part >= _parts.length - 1) {
      _finish(completed: true);
      return;
    }
    _part++;
    _partEnds = DateTime.now().add(Duration(seconds: _parts[_part].seconds));
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    final p = _parts[_part];
    _say('${p.label}. ${_minSec(p.seconds, spoken: true)}.');
  }

  void _togglePause() {
    setState(() {
      if (_pausedAt == null) {
        _pausedAt = DateTime.now();
        _gps?.pause();
        _tts.stop();
        _walkBeat.stop();
      } else {
        final gap = DateTime.now().difference(_pausedAt!);
        _pausedTotal += gap;
        _partEnds = _partEnds?.add(gap);
        _pausedAt = null;
        _shownPart = null;
        _gps?.resume();
        if (_kind == CardioKind.walk && _beat != null) _walkBeat.start(_beat!);
      }
    });
  }

  Duration get _moving {
    if (_startedAt == null) return Duration.zero;
    final end = _pausedAt ?? DateTime.now();
    return end.difference(_startedAt!) - _pausedTotal;
  }

  String _minSec(int seconds, {bool spoken = false}) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    if (spoken) {
      if (m == 0) return '$s seconds';
      return s == 0 ? '$m ${m == 1 ? 'minute' : 'minutes'}' : '$m minutes $s seconds';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String get _activityName {
    if (_plan != null && _sessionPlan != null) {
      return '${_plan!.name}: week ${widget.week}, session ${widget.session}';
    }
    return switch (_kind) {
      CardioKind.run => 'Run',
      CardioKind.cycle => 'Bike ride',
      _ => 'Walk',
    };
  }

  Future<String?> _askFeel() => showModalBottomSheet<String>(
    isScrollControlled: true,
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How did that feel?', style: Theme.of(ctx).textTheme.titleLarge),
              ListTile(title: const Text('Easy'), onTap: () => Navigator.pop(ctx, 'easy')),
              ListTile(title: const Text('About right'), onTap: () => Navigator.pop(ctx, 'right')),
              ListTile(
                title: const Text('Too hard'),
                subtitle: const Text('You can do this week again'),
                onTap: () => Navigator.pop(ctx, 'hard'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _finish({required bool completed}) async {
    if (_finishing) return;
    _finishing = true;
    _ticker?.cancel();
    await _gps?.stop();
    _tts.stop();
    _walkBeat.stop();
    final minutes = _moving.inMinutes;
    final meters = _gps != null && _gps!.tracker.meters >= 50 ? _gps!.tracker.meters : null;
    final others = ref.read(otherActivityProvider.notifier);
    final progressN = ref.read(cardioProgressProvider.notifier);
    final progress = ref.read(cardioProgressProvider);
    if (minutes >= 1) {
      await others.add(
        OtherActivity(id: uuid.v4(), date: DateTime.now(), name: _activityName, minutes: minutes, meters: meters),
      );
    }
    // A plan session counts as done when it ran to the end, or at least half of it was done.
    final half = (_sessionPlan?.seconds ?? 0) / 2;
    final countsDone = _sessionPlan != null && (completed || _moving.inSeconds >= half);
    if (countsDone && progress != null && progress.planId == widget.planId) {
      await progressN.set(progress.markDone(widget.week!, widget.session!));
    }
    if (!mounted) return;
    final feel = minutes >= 1 ? await _askFeel() : null;
    if (!mounted) return;
    if (feel == 'hard' && _plan != null && widget.week != null && widget.week! > 0) {
      final again = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Do week ${widget.week} again?'),
          content: const Text('Repeating a week is normal and helps your body catch up.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep going')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Repeat the week')),
          ],
        ),
      );
      final now = ref.read(cardioProgressProvider);
      if (again == true && now != null) await progressN.set(now.repeatWeek(widget.week!));
    }
    if (!mounted) return;
    if (minutes >= 1 && (_kind == CardioKind.run || _kind == CardioKind.walk)) {
      final pain = await showPainCheck(context, ref);
      if (!mounted) return;
      if (pain != null && adviseFor(pain) == PainAdvice.stopAndCheck) {
        final p = ref.read(activeProfileProvider);
        if (p != null) await ref.read(profilesProvider.notifier).upsert(p.copyWith(safeMode: true));
      }
    }
    if (!mounted) return;
    final miles = ref.read(settingsProvider).useLb;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline, size: 44),
        title: Text(minutes >= 1 ? 'Saved' : 'Session ended'),
        content: Text(
          minutes < 1
              ? 'Less than a minute, so nothing was saved.'
              : '$_activityName\n$minutes min'
                    '${meters == null ? '' : ' · ${distanceText(meters, miles: miles)}'}'
                    '${meters == null ? '' : ' · ${paceText(meters, _moving, miles: miles) ?? ''}'}'
                    '\nWell done for getting out there.',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
      ),
    );
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final p = ref.watch(activeProfileProvider);
    final miles = ref.watch(settingsProvider).useLb;
    if (!_free && _sessionPlan == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This session couldn\'t be found.')),
      );
    }
    if (p != null && _plan != null && !cardioPlanSuits(_plan!, p, pacing: ref.watch(pacingProvider).on)) {
      return Scaffold(
        appBar: AppBar(title: Text(_plan!.name)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Text('This plan doesn\'t suit you right now. ${cardioWhyNot(_plan!, p)}', style: text.bodyLarge),
        ),
      );
    }
    final part = _parts.isEmpty ? null : _parts[_part];
    final left = _partEnds == null
        ? 0
        : ((_pausedAt ?? DateTime.now()).isAfter(_partEnds!)
              ? 0
              : (_partEnds!.difference(_pausedAt ?? DateTime.now()).inMilliseconds / 1000).ceil());
    final meters = _gps?.tracker.meters;

    return Scaffold(
      appBar: AppBar(
        title: Text(_free ? _activityName : 'Week ${widget.week}, session ${widget.session}'),
        actions: [
          IconButton(
            tooltip: 'Stop and get help',
            icon: Icon(Icons.health_and_safety_outlined, color: scheme.error),
            onPressed: () async {
              final reported = await showGetHelp(context, ref);
              if (reported && context.mounted) context.pop();
            },
          ),
          IconButton(
            tooltip: _voiceOn ? 'Turn off spoken cues' : 'Turn on spoken cues',
            isSelected: _voiceOn,
            icon: const Icon(Icons.volume_off_outlined),
            selectedIcon: const Icon(Icons.volume_up_outlined),
            onPressed: () => setState(() => _voiceOn = !_voiceOn),
          ),
          if (_running) ...[
            IconButton(
              tooltip: _pausedAt == null ? 'Pause' : 'Resume',
              icon: Icon(_pausedAt == null ? Icons.pause_circle_outline : Icons.play_circle_outline),
              onPressed: _togglePause,
            ),
            TextButton(onPressed: () => _finish(completed: false), child: const Text('Finish')),
          ],
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!_running) ...[
              Text(_sessionPlan?.title ?? 'Open ${_activityName.toLowerCase()}', style: text.headlineMedium),
              if (_sessionPlan != null) Text('About ${_sessionPlan!.minutes} minutes', style: text.titleMedium),
              const SizedBox(height: 12),
              for (final pt in _parts)
                ListTile(
                  dense: true,
                  leading: Icon(pt.hard ? Icons.bolt_outlined : Icons.directions_walk),
                  title: Text(pt.label),
                  trailing: Text(_minSec(pt.seconds)),
                ),
              const SizedBox(height: 8),
              const Text(
                'Talk test: you should be able to talk in short sentences. If you can\'t, slow down. '
                'The app tells you out loud when to change, so you can put the phone in your pocket.',
              ),
              if (_kind == CardioKind.walk) ...[
                const SizedBox(height: 12),
                Text('Walking beat', style: text.titleMedium),
                const Text('A steady click to step in time with. 100 steps a minute is a brisk walk for most adults.'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Off'),
                      selected: _beat == null,
                      onSelected: (_) => setState(() => _beat = null),
                    ),
                    for (final b in walkBeatChoices)
                      ChoiceChip(
                        label: Text('$b a minute'),
                        selected: _beat == b,
                        onSelected: (_) => setState(() => _beat = b),
                      ),
                  ],
                ),
              ],
              if (_outdoor && (p?.age ?? 0) >= 13)
                Text(
                  ref.watch(gpsOnProvider)
                      ? 'Distance will be counted with GPS.'
                      : 'Distance isn\'t counted. You can turn GPS on in Walk, run and ride.',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start'),
                onPressed: _start,
              ),
            ] else ...[
              if (_pausedAt != null)
                Text('Paused', style: text.headlineMedium, textAlign: TextAlign.center)
              else if (part != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    Icon(part.hard ? Icons.bolt_outlined : Icons.directions_walk, size: 32),
                    Flexible(
                      child: Text(part.label, style: text.headlineSmall, textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Center(
                child: Text(
                  part != null ? _minSec(left) : _minSec(_moving.inSeconds),
                  style: text.displayLarge,
                  semanticsLabel: part != null ? '${_minSec(left, spoken: true)} left' : null,
                ),
              ),
              if (part != null && _part + 1 < _parts.length)
                Center(child: Text('Next: ${_parts[_part + 1].label}', style: text.titleMedium)),
              if (part != null) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: (_part + 1) / _parts.length),
                Center(child: Text('Part ${_part + 1} of ${_parts.length} · total ${_minSec(_moving.inSeconds)}')),
              ],
              if (meters != null) ...[
                const SizedBox(height: 16),
                Center(
                  child: Text(distanceText(meters, miles: miles), style: text.headlineMedium),
                ),
                if (paceText(meters, _moving, miles: miles) case final pace?) Center(child: Text(pace)),
              ],
              if (_gpsProblem != null) Text(_gpsProblem!, style: text.bodyMedium),
              const SizedBox(height: 24),
              if (part != null)
                OutlinedButton(
                  onPressed: _pausedAt != null ? null : () => setState(_nextPart),
                  child: const Text('Skip to the next part'),
                ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _pausedAt != null ? _togglePause : () => _finish(completed: false),
                child: Text(_pausedAt != null ? 'Resume' : 'Finish'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
