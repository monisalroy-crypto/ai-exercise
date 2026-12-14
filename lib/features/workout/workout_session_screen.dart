import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/voice.dart';
import '../../domain/exercise_library.dart';
import '../../domain/gym.dart';
import '../../domain/questionnaires.dart' show oneSideAtATime;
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
import '../../core/notifications.dart';
import '../../state/extra_providers.dart';
import '../../state/providers.dart';
import '../alone/alone_screens.dart';
import '../motion/motion_screens.dart';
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
  final _rir = <String, List<int>>{};
  final _sides = <String, Map<String, List<int>>>{};

  /// Reps for the left side in the current set, when logging sides apart (the reps row holds the right side).
  int? _leftNow;
  final _extra = <String, List<Map<String, dynamic>>>{};
  DateTime? _pausedAt;
  Duration _pausedTotal = Duration.zero;

  /// The order of sets (supersets and circuits change it) and where the person is in it.
  List<SessionStep> _order = const [];
  List<List<int>> _groups = const [];
  int _pos = 0;
  Grouping _grouping = Grouping.oneAtATime;
  final _skipped = <int>{};

  /// "How many more could you have done?" for the current set; null when not answered.
  int? _rirNow;

  /// Set when the current set is an extra warm-up or drop set.
  SetKind? _extraKind;

  /// Do a drop set straight after the last working set.
  bool _wantDrop = false;

  /// Working weight to go back to after a warm-up or drop set.
  double? _workingKg;

  int get _index => _order.isEmpty ? 0 : _order[_pos].item;
  int get _set => _order.isEmpty ? 1 : _order[_pos].set;

  // Timers use wall-clock end times so they keep counting if you switch apps.
  Timer? _ticker;
  final _tts = FlutterTts();
  late final _voice = VoiceListener(_onVoice, onProblem: _voiceProblem);
  DateTime? _holdEnds;
  DateTime? _restEnds;

  // While the app is in the background, a scheduled alert says when the rest is over, because the app's own
  // timer may not run then. It is cancelled as soon as the app is back on screen.
  late final AppLifecycleListener _life;

  void _restAlertWhenHidden() {
    final end = _restEnds;
    if (end != null && _pausedAt == null && end.isAfter(DateTime.now()) && _items.isNotEmpty) {
      Reminders.instance.restOver(at: end, next: _current.exercise.name);
    }
  }

  // Read up front: dispose() needs it, and ref can't be used once the screen is closing.
  late final AloneGuard _alone;

  @override
  void initState() {
    super.initState();
    _alone = ref.read(aloneGuardProvider.notifier);
    _life = AppLifecycleListener(
      onHide: _restAlertWhenHidden,
      onShow: () => Reminders.instance.cancelId(Reminders.restId),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _alone.start(
        expected: Duration(minutes: widget.minutes ?? 45),
        what: aloneWhat('workout'),
      );
      _begin();
    });
  }

  /// Sets the exercises and works out the order of sets.
  void _useItems(List<PlannedExercise> items, {int pos = 0}) {
    _items = items;
    final g = _gymTools ? Grouping.values.byName(ref.read(gymPrefsProvider).grouping) : Grouping.oneAtATime;
    _grouping = widget.routine != null ? Grouping.oneAtATime : g;
    _order = sessionOrder(items, _grouping);
    _groups = groupsFor(items, _grouping);
    _pos = _order.isEmpty ? 0 : pos.clamp(0, _order.length - 1);
  }

  bool get _gymTools => gymToolsOn(ref.read(activeProfileProvider), ref.read(gymPrefsProvider));

  Future<void> _begin() async {
    ref.read(myExercisesProvider);
    if (widget.routine case final id?) {
      final r = stretchRoutineById(id);
      final p = ref.read(activeProfileProvider);
      if (r != null && p != null) {
        setState(() {
          _useItems(routineFor(r, suitsPerson(p), age: p.age));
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
          _useItems([
            for (final id in favs[i].ids)
              if (exercisesById[id] case final e? when suits(e)) PlannedExercise(e),
          ]);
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
        setState(() {
          _lighter = l;
          _useItems(items);
          if (saved['grouping'] case final String g when Grouping.values.any((v) => v.name == g)) {
            _grouping = Grouping.values.byName(g);
            _order = sessionOrder(items, _grouping);
            _groups = groupsFor(items, _grouping);
          }
          final savedPos = saved['pos'] as int?;
          final idx = (saved['index'] as int? ?? 0).clamp(0, items.length - 1);
          _pos = savedPos != null
              ? savedPos.clamp(0, _order.length - 1)
              : _order.indexWhere((st) => st.item == idx).clamp(0, _order.length - 1);
          _skipped.addAll([for (final i in (saved['skipped'] as List?) ?? const []) (i as num).toInt()]);
          _done.addAll((saved['done'] as List).cast<String>());
          _amounts.addAll({for (final e in (saved['amounts'] as Map).entries) e.key as String: e.value as int});
          for (final e in ((saved['loadsKg'] as Map?) ?? const {}).entries) {
            _loads[e.key as String] = [for (final v in e.value as List) (v as num).toDouble()];
          }
          for (final e in ((saved['setReps'] as Map?) ?? const {}).entries) {
            _setReps[e.key as String] = [for (final v in e.value as List) (v as num).toInt()];
          }
          for (final e in ((saved['sideReps'] as Map?) ?? const {}).entries) {
            _sides[e.key as String] = {
              for (final s in (e.value as Map).entries)
                '${s.key}': [for (final v in s.value as List) (v as num).toInt()],
            };
          }
          for (final e in ((saved['setRir'] as Map?) ?? const {}).entries) {
            _rir[e.key as String] = [for (final v in e.value as List) (v as num).toInt()];
          }
          for (final e in ((saved['extraSets'] as Map?) ?? const {}).entries) {
            _extra[e.key as String] = [
              for (final v in (e.value as List).whereType<Map>()) Map<String, dynamic>.from(v),
            ];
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
      _useItems(
        widget.starter
            ? starterSession(day)
            : widget.minutes != null
            ? sessionForMinutes(day, widget.minutes!)
            : _lighter
            ? lighterSession(day)
            : day.all,
      );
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
    'pos': _pos,
    'grouping': _grouping.name,
    'skipped': [..._skipped],
    'setRir': {
      for (final e in _rir.entries) e.key: [...e.value],
    },
    'sideReps': {
      for (final e in _sides.entries)
        e.key: {
          for (final s in e.value.entries) s.key: [...s.value],
        },
    },
    'extraSets': {
      for (final e in _extra.entries) e.key: [...e.value],
    },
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

  /// Changes this rest by [delta] seconds and keeps the new rest time for that exercise.
  void _changeRest(int delta) {
    final e = _items[_order[(_pos - 1).clamp(0, _order.length - 1)].item].exercise;
    final now = _restFor(e);
    ref.read(gymPrefsProvider.notifier).setRest(e.id, now + delta);
    setState(() => _restEnds = _restEnds?.add(Duration(seconds: delta)));
  }

  Future<void> _pickGrouping() async {
    final g = await showModalBottomSheet<Grouping>(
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
                Text('How to do the strength exercises', style: Theme.of(ctx).textTheme.titleLarge),
                for (final v in Grouping.values)
                  ListTile(
                    leading: Icon(v == _grouping ? Icons.radio_button_checked : Icons.radio_button_off),
                    title: Text(groupingLabel(v)),
                    subtitle: Text(groupingHelp(v)),
                    onTap: () => Navigator.pop(ctx, v),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (g == null || g == _grouping || !mounted) return;
    await ref.read(gymPrefsProvider.notifier).setGrouping(g);
    final doneItems = {
      for (var i = 0; i < _items.length; i++)
        if (_done.contains(_items[i].exercise.id)) i,
    };
    final cur = _index;
    // Sets already done for the current exercise are kept; the new order starts from its next set.
    final setNow = _set;
    setState(() {
      _grouping = g;
      _order = sessionOrder(_items, g);
      _groups = groupsFor(_items, g);
      final at = _order.indexWhere(
        (st) => !doneItems.contains(st.item) && !_skipped.contains(st.item) && !(st.item == cur && st.set < setNow),
      );
      _pos = at < 0 ? 0 : at;
      _restEnds = null;
    });
    _saveProgress();
  }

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
    _showProgress();
    setState(() {});
  }

  String? _shown;

  /// Keeps the lock-screen notification in step with the session: current exercise, set, and the rest countdown.
  void _showProgress() {
    if (_items.isEmpty || _order.isEmpty) return;
    final e = _current.exercise;
    final rest = _restEnds;
    final sig = '$_pos|${rest?.millisecondsSinceEpoch}|${_pausedAt != null}';
    if (sig == _shown) return;
    _shown = sig;
    Reminders.instance.workoutProgress(
      title: rest != null ? 'Rest, then ${e.name}' : e.name,
      body: 'Set $_set of $_sets · ${_done.length} of ${_items.length} exercises done',
      done: _pos,
      total: _order.length,
      countdownTo: rest,
    );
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
    _life.dispose();
    Reminders.instance.cancelId(Reminders.restId);
    Reminders.instance.cancelId(Reminders.progressId);
    _alone.stopLater();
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

  double get _stepKg => ref.read(settingsProvider).useLb ? 2.5 * kgPerLb : 1;

  /// Today's suggested weight for the current exercise, from last time.
  WeightSuggestion? get _suggestion {
    final p = ref.read(activeProfileProvider);
    final plan = ref.read(planProvider);
    final allowHeavier =
        p != null && p.age >= 16 && !p.safeMode && !ref.read(pacingProvider).on && !(plan?.gentleOnly ?? false);
    return suggestWeight(
      ref.read(workoutLogProvider),
      _current.exercise.id,
      plannedReps: _plannedReps,
      stepKg: _stepKg,
      allowHeavier: allowHeavier && !_lighter,
      easyWeek: ref.read(easyWeekProvider),
      kettlebell: _current.exercise.equipment == Equipment.kettlebell,
      comebackFactor: ref.read(comebackProvider)?.weightFactor,
    );
  }

  /// Weight for this exercise: the suggestion (or what was used last time), until the person changes it.
  double? get _weightNow {
    final id = _current.exercise.id;
    if (_weightFor != id) {
      _weightFor = id;
      _weightKg = _loads[id]?.lastOrNull ?? _suggestion?.kg ?? lastLoadKg(ref.read(workoutLogProvider), id);
    }
    return _weightKg;
  }

  int _restFor(Exercise e) {
    final mine = ref.read(myExercisesProvider).where((m) => m.id == e.id).firstOrNull?.restSeconds;
    return ref.read(gymPrefsProvider).rest[e.id] ?? mine ?? defaultRestSeconds(e);
  }

  /// Left and right logged apart for this exercise (remembered per exercise).
  bool _sidesOn(Exercise e) =>
      oneSideAtATime(e) &&
      (ref.read(storageProvider).read<List<dynamic>>('sides:${ref.read(activeProfileProvider)?.id}') ?? const [])
          .contains(e.id);

  Future<void> _setSidesOn(Exercise e, bool on) async {
    final key = 'sides:${ref.read(activeProfileProvider)?.id}';
    final now = {...?ref.read(storageProvider).read<List<dynamic>>(key)?.map((x) => '$x')};
    on ? now.add(e.id) : now.remove(e.id);
    await ref.read(storageProvider).write(key, now.toList());
    setState(() => _leftNow = null);
  }

  bool get _showRir =>
      _gymTools &&
      _current.exercise.category == ExerciseCategory.strength &&
      _plannedReps != null &&
      _extraKind == null;

  void _startWarmUp() {
    final kg = _weightNow;
    setState(() {
      _extraKind = SetKind.warmUp;
      _workingKg = kg;
      if (kg != null) _weightKg = warmUpSetKg(kg, _stepKg);
    });
  }

  void _cancelExtra() => setState(() {
    if (_workingKg != null) _weightKg = _workingKg;
    _extraKind = null;
  });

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
    final e = _current.exercise;
    final id = e.id;
    if (_extraKind case final kind?) {
      (_extra[id] ??= []).add(ExtraSet(kind, reps: _reps, kg: _weighted ? _weightKg : null).toJson());
      setState(() {
        _extraKind = null;
        if (_workingKg != null) _weightKg = _workingKg;
        if (kind == SetKind.warmUp) _restEnds = DateTime.now().add(const Duration(seconds: 30));
      });
      if (kind == SetKind.drop) await _completeStep(rest: true);
      return;
    }
    if (_weighted && _weightNow != null) (_loads[id] ??= []).add(_weightKg!);
    if (_reps != null && _sidesOn(e)) {
      final l = _leftNow ?? _repsNow!;
      final m = _sides[id] ??= {'left': [], 'right': []};
      m['left']!.add(l);
      m['right']!.add(_repsNow!);
      (_setReps[id] ??= []).add(l < _repsNow! ? l : _repsNow!);
      _leftNow = null;
    } else if (_reps != null) {
      (_setReps[id] ??= []).add(_repsNow!);
    }
    if (_showRir) (_rir[id] ??= []).add(_rirNow ?? rirUnknown);
    _rirNow = null;
    if (_wantDrop && _set >= _sets && _weighted && _weightKg != null) {
      setState(() {
        _wantDrop = false;
        _workingKg = _weightKg;
        _extraKind = SetKind.drop;
        _weightKg = dropSetKg(_weightKg!, _stepKg);
      });
      return;
    }
    await _completeStep(rest: true);
  }

  /// Effort from "how many more could you have done?" on the last set, when answered: 3+ easy, 2 about right, else hard.
  String? _effortFromRir(String id) {
    final r = _rir[id]?.lastOrNull;
    if (r == null || r < 0) return null;
    return r >= 3 ? 'easy' : (r == 2 ? 'right' : 'hard');
  }

  /// Ends the current step. After an exercise's last set, asks how it felt and marks it done.
  Future<void> _completeStep({required bool rest}) async {
    final e = _current.exercise;
    if (_set >= _sets) {
      if (e.category == ExerciseCategory.strength) {
        final eff = _effortFromRir(e.id) ?? await _askEffort();
        if (eff != null) _effort[e.id] = eff;
      }
      _done.add(e.id);
      // Best set counts for personal bests; holds use the planned seconds.
      final done = _setReps[e.id];
      final amount = done != null && done.isNotEmpty
          ? done.reduce((a, b) => a > b ? a : b)
          : _current.reps ?? e.reps ?? _current.seconds ?? e.seconds;
      if (amount != null) _amounts[e.id] = amount;
    }
    _advance(rest: rest);
  }

  /// Moves to the next set still to do, resting first when the order calls for it.
  void _advance({required bool rest}) {
    _holdEnds = null;
    final from = _pos;
    final before = _index;
    var next = from + 1;
    while (next < _order.length &&
        (_skipped.contains(_order[next].item) || _done.contains(_items[_order[next].item].exercise.id))) {
      next++;
    }
    if (next >= _order.length) {
      _restEnds = null;
      _finish();
      return;
    }
    final restNow = rest && restAfter(_order, from, _groups);
    final restSeconds = _restFor(_items[_order[from].item].exercise);
    setState(() {
      _pos = next;
      _wantDrop = false;
      _extraKind = null;
      _restEnds = restNow ? DateTime.now().add(Duration(seconds: restSeconds)) : null;
    });
    if (_index != before) {
      _saveProgress();
      _speakCurrent();
    }
  }

  void _nextExercise() {
    _skipped.add(_index);
    _restEnds = null;
    _advance(rest: false);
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
            child: SingleChildScrollView(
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
      ),
    );
    return picked;
  }

  /// "How hard was that?" 1 to 5, used to adjust next week's plan.
  Future<int?> _askRpe() => showModalBottomSheet<int>(
    isScrollControlled: true,
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SingleChildScrollView(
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
    ),
  );

  Future<String?> _askEffort() => showModalBottomSheet<String>(
    isScrollControlled: true,
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: SingleChildScrollView(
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
    setRir: {
      for (final e in _rir.entries)
        if (_done.contains(e.key)) e.key: e.value,
    },
    extraSets: {
      for (final e in _extra.entries)
        if (_done.contains(e.key)) e.key: e.value,
    },
    sideReps: {
      for (final e in _sides.entries)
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
          PopupMenuButton<String>(
            tooltip: 'More',
            onSelected: (v) => v == 'fav' ? _saveFavourite() : _pickGrouping(),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'fav', child: Text('Save as a favourite')),
              if (_gymTools && widget.routine == null)
                PopupMenuItem(value: 'group', child: Text('Workout style: ${groupingLabel(_grouping)}')),
            ],
          ),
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
                          _extraKind != null
                              ? '${setKindLabel(_extraKind!)} · not counted in your bests'
                              : 'Set $_set of $_sets · ${item.dose}',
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
                        if (_reps != null && oneSideAtATime(e) && _extraKind == null)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Log left and right separately'),
                            value: _sidesOn(e),
                            onChanged: (v) => _setSidesOn(e, v),
                          ),
                        if (_reps != null && _sidesOn(e) && _extraKind == null)
                          _RepsRow(
                            label: 'Left side',
                            reps: _leftNow ?? _reps!,
                            onChanged: (r) => setState(() => _leftNow = r),
                          ),
                        if (_reps != null)
                          _RepsRow(
                            label: _sidesOn(e) && _extraKind == null ? 'Right side' : 'Reps this set',
                            reps: _reps!,
                            onChanged: (r) => setState(() => _repsNow = r),
                          ),
                        if (_reps != null && (canCountWithPocket(e) || noseTapMoves.contains(e.id)))
                          TextButton.icon(
                            icon: Icon(noseTapMoves.contains(e.id) ? Icons.touch_app_outlined : Icons.phone_android),
                            label: Text(
                              noseTapMoves.contains(e.id)
                                  ? 'Count with nose taps'
                                  : 'Count with the phone in my pocket',
                            ),
                            onPressed: () async {
                              final n = await Navigator.of(context).push<int>(
                                MaterialPageRoute(
                                  builder: (_) => noseTapMoves.contains(e.id)
                                      ? const NoseTapScreen()
                                      : PocketCountScreen(exerciseId: e.id),
                                ),
                              );
                              if (n != null && n > 0) setState(() => _repsNow = n);
                            },
                          ),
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
                        if (_weighted && _extraKind == null && (_loads[e.id]?.isEmpty ?? true))
                          if (_suggestion case final sg?)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Suggested ${formatWeight(sg.kg, lb: settings.useLb)}. ${sg.reason}',
                                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                        if (_extraKind == SetKind.warmUp)
                          _ExtraBanner(
                            text: 'Warm-up set: about half your weight, easy reps. Then a short rest.',
                            onCancel: _cancelExtra,
                          ),
                        if (_extraKind == SetKind.drop)
                          _ExtraBanner(
                            text:
                                'Drop set: about 20% lighter, go straight in with no rest. Stop when your form slips.',
                            onCancel: () async {
                              _cancelExtra();
                              await _completeStep(rest: true);
                            },
                          ),
                        if (_gymTools && _weighted && _extraKind == null) ...[
                          if (_set == 1 && (_loads[e.id]?.isEmpty ?? true) && !(_extra[e.id]?.isNotEmpty ?? false))
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                icon: const Icon(Icons.trending_up),
                                label: const Text('Do a warm-up set first'),
                                onPressed: _startWarmUp,
                              ),
                            ),
                          if (_set >= _sets)
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _wantDrop,
                              title: const Text('Add a drop set after this one'),
                              subtitle: const Text('One more set straight away, about 20% lighter'),
                              onChanged: (v) => setState(() => _wantDrop = v ?? false),
                            ),
                        ],
                        if (_showRir && rest == 0) ...[
                          const SizedBox(height: 8),
                          Text('After this set: how many more could you have done?', style: text.titleSmall),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final r in rirChoices)
                                ChoiceChip(
                                  label: Text(rirLabel(r)),
                                  selected: _rirNow == r,
                                  onSelected: (on) => setState(() => _rirNow = on ? r : null),
                                ),
                            ],
                          ),
                        ],
                        if (_grouping != Grouping.oneAtATime && _pos + 1 < _order.length)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${groupingLabel(_grouping)} · next: ${_items[_order[_pos + 1].item].exercise.name}'
                              '${restAfter(_order, _pos, _groups) ? ' after a rest' : ', no rest'}',
                              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                            ),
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
                                  Text(
                                    'Rest for ${_items[_order[(_pos - 1).clamp(0, _order.length - 1)].item].exercise.name}: '
                                    '${_restFor(_items[_order[(_pos - 1).clamp(0, _order.length - 1)].item].exercise)}s. '
                                    'Changes are kept for next time.',
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium,
                                  ),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 8,
                                    children: [
                                      OutlinedButton(onPressed: () => _changeRest(-15), child: const Text('-15s')),
                                      OutlinedButton(onPressed: () => _changeRest(15), child: const Text('+15s')),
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
  const _RepsRow({required this.reps, required this.onChanged, this.label = 'Reps this set'});
  final String label;
  final int reps;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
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

/// Shown during a warm-up or drop set, with a way to cancel it.
class _ExtraBanner extends StatelessWidget {
  const _ExtraBanner({required this.text, required this.onCancel});
  final String text;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: Theme.of(context).textTheme.bodyLarge),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: onCancel, child: const Text('Skip this extra set')),
          ),
        ],
      ),
    ),
  );
}
