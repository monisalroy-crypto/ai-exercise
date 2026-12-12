import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/voice.dart';
import '../../domain/exercise_library.dart';
import '../../domain/plan_builder.dart' show suitsPerson;
import '../../domain/voice_commands.dart';
import '../../core/health_service.dart';
import '../../domain/history.dart';
import '../../domain/models.dart';
import '../../domain/progression.dart';
import '../../domain/reminders.dart';
import '../../domain/safety.dart';
import '../../domain/stretching.dart';
import '../../domain/trends.dart';
import '../../state/providers.dart';
import '../safety/recovery_widgets.dart';
import '../safety/safety_widgets.dart';
import '../library/exercise_media.dart';

/// Lighter version of a day for low-energy days: one set each, and only the
/// first half of the main block.
List<PlannedExercise> lighterSession(PlanDay day) {
  PlannedExercise one(PlannedExercise p) =>
      PlannedExercise(p.exercise, sets: 1, reps: p.reps ?? p.exercise.reps, seconds: p.seconds ?? p.exercise.seconds);
  final main = day.main.take((day.main.length / 2).ceil());
  return [...day.warmUp, ...main.map(one), ...day.physio.map(one), ...day.coolDown];
}

/// Steps through today's exercises set by set, with a rest timer, effort
/// check, pain check and a saved summary.
class WorkoutSessionScreen extends ConsumerStatefulWidget {
  const WorkoutSessionScreen({super.key, this.starter = false, this.favourite, this.minutes, this.routine});

  /// Short 5-minute version, for busy days and coming back after a break.
  final bool starter;

  /// Index of a saved favourite routine to do instead of today's plan.
  final int? favourite;

  /// Fit today's plan into this many minutes ("make me a 20-minute session").
  final int? minutes;

  /// Id of a ready-made stretch and mobility routine to do instead of today's plan.
  final String? routine;

  @override
  ConsumerState<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends ConsumerState<WorkoutSessionScreen> {
  List<PlannedExercise> _items = const [];
  bool _ready = false;
  bool _lighter = false;
  final _started = DateTime.now();
  final _done = <String>[];
  final _scores = <String, int>{};
  final _effort = <String, String>{};
  final _amounts = <String, int>{};
  final _loads = <String, List<double>>{};
  final _setReps = <String, List<int>>{};

  /// Reps for the current set; starts at the planned number.
  int? _repsNow;
  String? _repsFor;

  /// Weight for the current set, in kg; null until the person sets it.
  double? _weightKg;
  String? _weightFor;
  DateTime? _pausedAt;
  Duration _pausedTotal = Duration.zero;
  int _index = 0;
  int _set = 1;

  // Timers use wall-clock end times so they keep counting if you switch apps.
  Timer? _ticker;
  final _tts = FlutterTts();
  late final _voice = VoiceListener(_onVoice, onProblem: _voiceProblem);
  DateTime? _holdEnds;
  DateTime? _restEnds;
  int _restSeconds = 60;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  Future<void> _begin() async {
    if (widget.routine case final id?) {
      final r = stretchRoutineById(id);
      final p = ref.read(activeProfileProvider);
      if (r != null && p != null) {
        setState(() {
          _items = routineFor(r, suitsPerson(p), age: p.age);
          _ready = true;
        });
        if (_items.isNotEmpty) {
          _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
          _speakCurrent();
        }
        return;
      }
    }
    if (widget.favourite case final i?) {
      final favs = readFavourites(ref);
      final p = ref.read(activeProfileProvider);
      if (i < favs.length && p != null) {
        final suits = suitsPerson(p);
        setState(() {
          _items = [
            for (final id in favs[i].ids)
              if (exercisesById[id] case final e? when suits(e)) PlannedExercise(e),
          ];
          _ready = true;
        });
        if (_items.isNotEmpty) {
          _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
          _speakCurrent();
        }
        return;
      }
    }
    final plan = ref.read(planProvider)!;
    var day = plan.forWeekday(DateTime.now().weekday);
    if ((widget.starter || widget.minutes != null) && day.all.isEmpty) {
      day = plan.days.firstWhere((d) => d.all.isNotEmpty, orElse: () => day);
    }
    final saved = savedSession(ref);
    if (saved != null && saved['starter'] == widget.starter && saved['minutes'] == widget.minutes && mounted) {
      final resume = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pick up where you left off?'),
          content: Text('You did ${(saved['done'] as List).length} exercises earlier today.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Start again')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
          ],
        ),
      );
      if (!mounted) return;
      if (resume == true) {
        final l = saved['lighter'] as bool;
        final items = widget.starter
            ? starterSession(day)
            : widget.minutes != null
            ? sessionForMinutes(day, widget.minutes!)
            : l
            ? lighterSession(day)
            : day.all;
        final idx = (saved['index'] as int).clamp(0, items.length - 1);
        setState(() {
          _lighter = l;
          _items = items;
          _index = idx;
          _done.addAll((saved['done'] as List).cast<String>());
          _amounts.addAll({for (final e in (saved['amounts'] as Map).entries) e.key as String: e.value as int});
          for (final e in ((saved['loadsKg'] as Map?) ?? const {}).entries) {
            _loads[e.key as String] = [for (final v in e.value as List) (v as num).toDouble()];
          }
          for (final e in ((saved['setReps'] as Map?) ?? const {}).entries) {
            _setReps[e.key as String] = [for (final v in e.value as List) (v as num).toInt()];
          }
          _ready = true;
        });
        _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
        _speakCurrent();
        return;
      }
    }
    if (!mounted) return;
    if (ref.read(activeProfileProvider)?.conditionIds.contains('diabetes') ?? false) {
      final go = await showDiabetesCheck(context);
      if (!mounted) return;
      if (!go) {
        Navigator.of(context).maybePop();
        return;
      }
    }
    final lighter = await showMoodCheck(context, ref);
    if (!mounted) return;
    setState(() {
      _lighter = widget.starter || (lighter ?? false);
      _items = widget.starter
          ? starterSession(day)
          : widget.minutes != null
          ? sessionForMinutes(day, widget.minutes!)
          : _lighter
          ? lighterSession(day)
          : day.all;
      _ready = true;
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
    _speakCurrent();
  }

  String get _progressKey => 'session:${ref.read(activeProfileProvider)?.id}';

  /// Saves where the person is, so the workout can be resumed later today.
  /// Favourites and stretch routines are short and aren't resumed, so they
  /// don't overwrite a saved place in today's plan.
  Future<void> _saveProgress() async {
    if (widget.favourite != null || widget.routine != null) return;
    await _saveToday();
  }

  Future<void> _saveToday() => ref.read(storageProvider).write(_progressKey, {
    'date': DateTime.now().toIso8601String(),
    'index': _index,
    'done': [..._done],
    'amounts': {..._amounts},
    'loadsKg': {
      for (final e in _loads.entries) e.key: [...e.value],
    },
    'setReps': {
      for (final e in _setReps.entries) e.key: [...e.value],
    },
    'lighter': _lighter,
    'starter': widget.starter,
    'minutes': widget.minutes,
  });

  void _togglePause() {
    setState(() {
      if (_pausedAt == null) {
        _pausedAt = DateTime.now();
      } else {
        final gap = DateTime.now().difference(_pausedAt!);
        _pausedTotal += gap;
        _holdEnds = _holdEnds?.add(gap);
        _restEnds = _restEnds?.add(gap);
        _pausedAt = null;
      }
    });
    if (_pausedAt != null) _tts.stop();
  }

  bool get _powerOn {
    final p = ref.read(activeProfileProvider);
    return p != null && powerAllowedFor(p) && (ref.read(storageProvider).read<bool>('powerCues:${p.id}') ?? false);
  }

  bool get _readAloud => ref.read(settingsProvider).readAloud || (ref.read(activeProfileProvider)?.simpleMode ?? false);

  /// Reads the exercise name, amount and steps aloud, for simple mode.
  Future<void> _speakCurrent({bool force = false}) async {
    if ((!_readAloud && !force) || _items.isEmpty) return;
    final p = _current;
    final amount = (p.reps ?? p.exercise.reps) != null
        ? '${p.reps ?? p.exercise.reps} times'
        : '${p.seconds ?? p.exercise.seconds} seconds';
    try {
      await _tts.setSpeechRate(0.45);
      await _tts.speak('${p.exercise.name}. $amount. ${p.exercise.steps.join(' ')}');
    } catch (_) {}
  }

  void _tick() {
    if (!mounted || _pausedAt != null) return;
    final now = DateTime.now();
    if (_holdEnds != null && now.isAfter(_holdEnds!)) {
      _holdEnds = null;
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.alert);
    }
    if (_restEnds != null && now.isAfter(_restEnds!)) {
      _restEnds = null;
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.alert);
    }
    setState(() {});
  }

  void _onVoice(VoiceCommand c) {
    if (!mounted || _items.isEmpty) return;
    final paused = _pausedAt != null;
    switch (c) {
      case VoiceCommand.pause:
        if (!paused) _togglePause();
      case VoiceCommand.resume:
        if (paused) _togglePause();
      case VoiceCommand.done:
        if (!paused && _restEnds == null && ModalRoute.of(context)?.isCurrent == true) _setDone();
      case VoiceCommand.skip:
        if (!paused && ModalRoute.of(context)?.isCurrent == true) _nextExercise();
      case VoiceCommand.skipRest:
        setState(() => _restEnds = null);
      case VoiceCommand.repeat:
        _speakCurrent(force: true);
    }
  }

  void _voiceProblem(String message) {
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleVoice() async {
    if (_voice.isOn) {
      await _voice.stop();
    } else if (await _voice.start() && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listening. $voiceHelp')));
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _voice.stop();
    _ticker?.cancel();
    _tts.stop();
    super.dispose();
  }

  PlannedExercise get _current => _items[_index];
  int get _sets => _current.sets ?? _current.exercise.sets;
  int? get _holdSeconds => _current.seconds ?? _current.exercise.seconds;

  int _left(DateTime? end) =>
      end == null ? 0 : (end.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(0, 9999);

  WorkoutLog? get _lastTime {
    final id = _current.exercise.id;
    final logs = ref.read(workoutLogProvider).where((l) => l.exerciseIds.contains(id)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return logs.firstOrNull;
  }

  Future<void> _saveFavourite() async {
    final ctrl = TextEditingController(text: 'My routine');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save these exercises as a favourite'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await saveFavourite(ref, Favourite(name, [for (final i in _items) i.exercise.id]));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved "$name" on Today.')));
  }

  Future<void> _editNote(String id) async {
    final ctrl = TextEditingController(text: exerciseNote(ref, id));
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('My note'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'For example: seat height 4, use the blue band'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (note == null) return;
    await setExerciseNote(ref, id, note);
    setState(() {});
  }

  bool get _weighted =>
      _current.exercise.equipment == Equipment.dumbbells || _current.exercise.equipment == Equipment.kettlebell;

  /// Weight for this exercise: what was used last time, until the person changes it.
  double? get _weightNow {
    final id = _current.exercise.id;
    if (_weightFor != id) {
      _weightFor = id;
      _weightKg = _loads[id]?.lastOrNull ?? lastLoadKg(ref.read(workoutLogProvider), id);
    }
    return _weightKg;
  }

  int? get _plannedReps => _current.reps ?? _current.exercise.reps;

  /// Reps for this set: the planned number, or what the person did last set.
  int? get _reps {
    final id = _current.exercise.id;
    if (_repsFor != id) {
      _repsFor = id;
      _repsNow = _plannedReps;
    }
    return _repsNow;
  }

  Future<void> _setDone() async {
    _holdEnds = null;
    final id = _current.exercise.id;
    if (_weighted && _weightNow != null) (_loads[id] ??= []).add(_weightKg!);
    if (_reps != null) (_setReps[id] ??= []).add(_repsNow!);
    if (_set < _sets) {
      setState(() {
        _set++;
        _restEnds = DateTime.now().add(Duration(seconds: _restSeconds));
      });
      return;
    }
    if (_current.exercise.category == ExerciseCategory.strength) {
      final e = await _askEffort();
      if (e != null) _effort[_current.exercise.id] = e;
    }
    _done.add(_current.exercise.id);
    // Best set counts for personal bests; holds use the planned seconds.
    final done = _setReps[_current.exercise.id];
    final amount = done != null && done.isNotEmpty
        ? done.reduce((a, b) => a > b ? a : b)
        : _current.reps ?? _current.exercise.reps ?? _current.seconds ?? _current.exercise.seconds;
    if (amount != null) _amounts[_current.exercise.id] = amount;
    _nextExercise();
  }

  void _nextExercise() {
    _holdEnds = null;
    _restEnds = null;
    if (_index < _items.length - 1) {
      setState(() {
        _index++;
        _set = 1;
      });
      _saveProgress();
      _speakCurrent();
    } else {
      _finish();
    }
  }

  /// After sharp pain: which exercises hurt? Those are paused until the
  /// person says a doctor or physio has looked at it.
  Future<Set<String>> _askWhichHurt() async {
    final picked = <String>{};
    final names = {for (final p in _items) p.exercise.id: p.exercise.name};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Which exercise hurt?', style: Theme.of(ctx).textTheme.titleLarge),
                const Text('We\'ll pause it until you\'ve had it checked.'),
                for (final id in _done.toSet())
                  CheckboxListTile(
                    value: picked.contains(id),
                    title: Text(names[id] ?? id),
                    onChanged: (v) => setSheet(() => v == true ? picked.add(id) : picked.remove(id)),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return picked;
  }

  /// "How hard was that?" 1 to 5, used to adjust next week's plan.
  Future<int?> _askRpe() => showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How hard was that overall?', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Your answer helps the app make next week a little easier or harder.'),
            const SizedBox(height: 12),
            for (final (i, label) in rpeLabels.indexed)
              ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text(label),
                onTap: () => Navigator.pop(ctx, i + 1),
              ),
          ],
        ),
      ),
    ),
  );

  Future<String?> _askEffort() => showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('Could you have done 2 more?', style: Theme.of(ctx).textTheme.titleLarge),
            ),
            ListTile(
              title: const Text('Yes, easily'),
              subtitle: const Text('We\'ll make it a bit harder next time'),
              onTap: () => Navigator.pop(ctx, 'easy'),
            ),
            ListTile(
              title: const Text('Just about'),
              subtitle: const Text('About right'),
              onTap: () => Navigator.pop(ctx, 'right'),
            ),
            ListTile(
              title: const Text('No'),
              subtitle: const Text('We\'ll ease it next time'),
              onTap: () => Navigator.pop(ctx, 'hard'),
            ),
          ],
        ),
      ),
    ),
  );

  WorkoutLog _logEntry(int minutes, int? rpe) => WorkoutLog(
    id: uuid.v4(),
    date: DateTime.now(),
    exerciseIds: _done,
    minutes: minutes,
    formScores: _scores,
    effort: _effort,
    lighter: _lighter,
    rpe: rpe,
    amounts: _amounts,
    loadsKg: {
      for (final e in _loads.entries)
        if (_done.contains(e.key)) e.key: e.value,
    },
    setReps: {
      for (final e in _setReps.entries)
        if (_done.contains(e.key)) e.key: e.value,
    },
  );

  /// Set once End is pressed, so a double tap can't save the workout twice.
  bool _finishing = false;

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _ticker?.cancel();
    // Read everything needed to save before any dialog, so the workout is saved even if the screen closes while
    // a dialog is open. The resume copy is deleted only after the workout is safely in the log.
    final storage = ref.read(storageProvider);
    final progressKey = _progressKey;
    final keepsResume = widget.favourite == null && widget.routine == null;
    final logNotifier = ref.read(workoutLogProvider.notifier);
    final minutes = (DateTime.now().difference(_started) - _pausedTotal).inMinutes;
    final rpe = _done.isEmpty || !mounted ? null : await _askRpe();
    if (!mounted) {
      if (_done.isNotEmpty) await logNotifier.add(_logEntry(minutes, rpe));
      if (keepsResume) await storage.delete(progressKey);
      return;
    }
    var bests = const <String>[];
    if (_done.isNotEmpty) {
      bests = newBestsIn(
        WorkoutLog(
          id: '',
          date: DateTime.now(),
          exerciseIds: _done,
          amounts: _amounts,
          loadsKg: _loads,
          setReps: _setReps,
        ),
        ref.read(workoutLogProvider),
      );
      await logNotifier.add(_logEntry(minutes, rpe));
      final hcId = ref.read(settingsProvider).healthProfileId;
      if (healthConnectAllowed(ref.read(activeProfileProvider), hcId)) {
        HealthService.instance.writeSession(
          _started,
          DateTime.now(),
          exercises: [
            for (final p in _items)
              if (_done.contains(p.exercise.id)) p.exercise,
          ],
        );
      }
    }
    if (keepsResume) await storage.delete(progressKey);
    if (!mounted) return;
    final pain = _done.isEmpty ? null : await showPainCheck(context, ref);
    if (!mounted) return;
    if (pain != null && adviseFor(pain) == PainAdvice.stopAndCheck) {
      final hurt = await _askWhichHurt();
      final p = ref.read(activeProfileProvider);
      if (p != null) {
        await ref
            .read(profilesProvider.notifier)
            .upsert(p.copyWith(safeMode: true, pausedExercises: {...p.pausedExercises, ...hurt}));
      }
    }
    if (!mounted) return;
    final kid = (ref.read(activeProfileProvider)?.age ?? 18) < 13;
    final avgForm = _scores.isEmpty ? null : _scores.values.reduce((a, b) => a + b) ~/ _scores.length;
    if (_done.isNotEmpty && _readAloud) {
      final names = [
        for (final id in bests)
          if (exercisesById[id] case final e?) e.name,
      ];
      try {
        await _tts.speak(pepTalk(ref.read(workoutLogProvider), DateTime.now(), bestNames: names));
      } catch (_) {}
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(kid && _done.isNotEmpty ? Icons.star_rounded : Icons.check_circle_outline, size: 44),
        title: Text(_done.isEmpty ? 'Session ended' : (kid ? 'Mission complete!' : 'Saved')),
        content: Text(
          _done.isEmpty
              ? 'Nothing was logged this time. That\'s OK: try a 1-minute exercise snack later.'
              : 'You did ${_done.length} of ${_items.length} exercises in $minutes min.'
                    '${avgForm == null ? '' : '\nForm: $avgForm%'}'
                    '${bests.isEmpty ? '' : '\nNew personal best: ${bests.map((id) => _items.firstWhere((p) => p.exercise.id == id).exercise.name).join(', ')}!'}'
                    '${kid ? '\nYou earned a star. Great moving!' : '\nWell done for showing up.'}',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
      ),
    );
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    if (!_ready) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_items.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Session')),
        body: const Center(child: Text('Nothing planned today. Enjoy your rest!')),
      );
    }
    final item = _current;
    final e = item.exercise;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final rest = _left(_restEnds);
    final hold = _left(_holdEnds);
    final last = _lastTime;

    return Scaffold(
      appBar: AppBar(
        title: Text('${_index + 1} of ${_items.length}${_lighter ? ' · lighter' : ''}'),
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
            tooltip: _voice.isOn ? 'Turn off voice commands' : 'Voice commands',
            isSelected: _voice.isOn,
            icon: const Icon(Icons.mic_none),
            selectedIcon: const Icon(Icons.mic),
            onPressed: _toggleVoice,
          ),
          IconButton(tooltip: 'Save as a favourite', icon: const Icon(Icons.star_outline), onPressed: _saveFavourite),
          IconButton(
            tooltip: _pausedAt == null ? 'Pause' : 'Resume',
            icon: Icon(_pausedAt == null ? Icons.pause_circle_outline : Icons.play_circle_outline),
            onPressed: _togglePause,
          ),
          TextButton(onPressed: _finish, child: const Text('End')),
        ],
      ),
      body: _pausedAt != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.pause_circle_outline, size: 96, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text('Paused', style: text.headlineMedium),
                  const SizedBox(height: 8),
                  const Text('Take your time. Timers are stopped.'),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Resume'),
                    onPressed: _togglePause,
                  ),
                ],
              ),
            )
          : SafeArea(
              child: Column(
                children: [
                  LinearProgressIndicator(value: (_index + 1) / _items.length),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(e.name, style: text.headlineMedium)),
                            IconButton(
                              tooltip: 'My note for this exercise',
                              icon: const Icon(Icons.edit_note),
                              onPressed: () => _editNote(e.id),
                            ),
                          ],
                        ),
                        if (exerciseNote(ref, e.id) case final n when n.isNotEmpty)
                          Text('My note: $n', style: text.bodyLarge?.copyWith(fontStyle: FontStyle.italic)),
                        Text(
                          'Set $_set of $_sets · ${item.dose}',
                          style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        if (last != null)
                          Text(
                            'Last time: done'
                            '${last.formScores[e.id] != null ? ', form ${last.formScores[e.id]}%' : ''}'
                            '${last.effort[e.id] == 'easy'
                                ? ', felt easy'
                                : last.effort[e.id] == 'hard'
                                ? ', felt hard'
                                : ''}',
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        if (_reps != null) _RepsRow(reps: _reps!, onChanged: (r) => setState(() => _repsNow = r)),
                        if (_setReps[e.id]?.isNotEmpty ?? false)
                          Text(
                            'Done: ${[for (var i = 0; i < _setReps[e.id]!.length; i++) '${_setReps[e.id]![i]}${(_loads[e.id]?.length ?? 0) > i ? ' × ${formatWeight(_loads[e.id]![i], lb: ref.watch(settingsProvider).useLb)}' : ''}'].join(', ')}',
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        if (_weighted)
                          _WeightRow(
                            kg: _weightNow,
                            lb: ref.watch(settingsProvider).useLb,
                            onChanged: (kg) => setState(() => _weightKg = kg),
                          ),
                        const SizedBox(height: 12),
                        if (rest > 0)
                          Card(
                            color: scheme.secondaryContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  Text('Rest', style: text.titleMedium),
                                  Text('$rest', style: text.displayLarge),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 8,
                                    children: [
                                      OutlinedButton(
                                        onPressed: () => setState(() {
                                          _restSeconds = (_restSeconds - 30).clamp(30, 300);
                                          _restEnds = _restEnds?.subtract(const Duration(seconds: 30));
                                        }),
                                        child: const Text('-30s'),
                                      ),
                                      OutlinedButton(
                                        onPressed: () => setState(() {
                                          _restSeconds = (_restSeconds + 30).clamp(30, 300);
                                          _restEnds = _restEnds?.add(const Duration(seconds: 30));
                                        }),
                                        child: const Text('+30s'),
                                      ),
                                      TextButton(
                                        onPressed: () => setState(() => _restEnds = null),
                                        child: const Text('Skip rest'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (hasMedia(e.id))
                          ExerciseMedia(key: ValueKey(e.id), exerciseId: e.id, height: 200),
                        const SizedBox(height: 12),
                        if (_powerOn && powerSuits(e))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(powerCue, style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                          ),
                        for (final s in e.steps)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('•  '),
                                Expanded(child: Text(s, style: text.bodyLarge)),
                              ],
                            ),
                          ),
                        if (_holdSeconds != null && rest == 0) ...[
                          const SizedBox(height: 16),
                          Center(child: Text(hold > 0 ? '$hold' : '${_holdSeconds}s', style: text.displayMedium)),
                          Center(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.timer_outlined),
                              label: Text(hold > 0 ? 'Restart timer' : 'Start timer'),
                              onPressed: () =>
                                  setState(() => _holdEnds = DateTime.now().add(Duration(seconds: _holdSeconds!))),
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
                        if (e.formCheck != null && !settings.noCamera)
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.videocam_outlined),
                              label: const Text('Do this set with camera form check'),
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
                              child: OutlinedButton(onPressed: _nextExercise, child: const Text('Skip')),
                            ),
                            Expanded(
                              flex: 2,
                              child: FilledButton(onPressed: _setDone, child: Text(_set < _sets ? 'Set done' : 'Done')),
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

/// Today's unfinished session for the active person, if any.
Map<dynamic, dynamic>? savedSession(WidgetRef ref) {
  final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>('session:${ref.read(activeProfileProvider)?.id}');
  if (raw == null) return null;
  final d = DateTime.tryParse(raw['date'] as String? ?? '');
  final now = DateTime.now();
  if (d == null || d.year != now.year || d.month != now.month || d.day != now.day) return null;
  return raw;
}

/// Weight used for the current set, with - and + buttons. Tapping the number lets you type it.
class _WeightRow extends StatelessWidget {
  const _WeightRow({required this.kg, required this.lb, required this.onChanged});
  final double? kg;
  final bool lb;
  final ValueChanged<double?> onChanged;

  double get _step => lb ? 2.5 * kgPerLb : 1;

  Future<void> _type(BuildContext context) async {
    final c = TextEditingController(text: kg == null ? '' : formatWeight(kg!, lb: lb).split(' ').first);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Weight used'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: lb ? 'lb' : 'kg', helperText: 'For one dumbbell or kettlebell'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
        ],
      ),
    );
    if (v == null) return;
    final n = double.tryParse(v.trim().replaceAll(',', '.'));
    if (n == null || n <= 0 || n > 500) return;
    onChanged(lb ? n * kgPerLb : n);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (kg == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          icon: const Icon(Icons.fitness_center),
          label: const Text('Add the weight you\'re using'),
          onPressed: () => _type(context),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Text('Weight', style: text.titleMedium),
          const Spacer(),
          IconButton.outlined(
            tooltip: 'Lighter',
            icon: const Icon(Icons.remove),
            onPressed: kg! - _step <= 0 ? null : () => onChanged(kg! - _step),
          ),
          TextButton(
            onPressed: () => _type(context),
            child: Text(formatWeight(kg!, lb: lb), style: text.titleLarge),
          ),
          IconButton.outlined(tooltip: 'Heavier', icon: const Icon(Icons.add), onPressed: () => onChanged(kg! + _step)),
        ],
      ),
    );
  }
}

/// Reps done in this set, with - and + buttons.
class _RepsRow extends StatelessWidget {
  const _RepsRow({required this.reps, required this.onChanged});
  final int reps;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Text('Reps this set', style: Theme.of(context).textTheme.titleMedium),
        const Spacer(),
        IconButton.outlined(
          tooltip: 'Fewer reps',
          icon: const Icon(Icons.remove),
          onPressed: reps <= 1 ? null : () => onChanged(reps - 1),
        ),
        SizedBox(
          width: 56,
          child: Text('$reps', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        ),
        IconButton.outlined(
          tooltip: 'More reps',
          icon: const Icon(Icons.add),
          onPressed: reps >= 200 ? null : () => onChanged(reps + 1),
        ),
      ],
    ),
  );
}
