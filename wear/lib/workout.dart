import 'protocol.dart';

enum Stage { exercise, hold, rest, finished }

/// Steps through today's session on the watch: each set, a rest after it, then the next exercise.
class WatchWorkout {
  WatchWorkout(this.session, {DateTime? now}) : started = now ?? DateTime.now();

  final WatchSession session;
  final DateTime started;
  int item = 0;
  int set = 1;
  Stage stage = Stage.exercise;

  /// Seconds left in a hold or rest.
  int remaining = 0;
  final Map<String, int> setsDone = {};

  /// Heart-rate readings from the watch sensor during the session.
  final List<int> heart = [];
  int? get lastHeart => heart.isEmpty ? null : heart.last;

  WatchItem get current => session.items[item];
  bool get isLastSet => set >= current.sets;
  bool get isLastItem => item >= session.items.length - 1;

  /// "Set 2 of 3 · 10 reps" or "Set 1 of 2 · hold 30 s".
  String get setLine {
    final what = current.seconds != null ? 'hold ${current.seconds} s' : '${current.reps} reps';
    return 'Set $set of ${current.sets} · $what';
  }

  /// Starts a timed hold.
  void startHold() {
    if (current.seconds == null) return;
    stage = Stage.hold;
    remaining = current.seconds!;
  }

  /// One second passed. Returns true when a hold or rest just ended (time to buzz).
  bool tick() {
    if (stage != Stage.hold && stage != Stage.rest) return false;
    remaining = remaining > 0 ? remaining - 1 : 0;
    if (remaining > 0) return false;
    if (stage == Stage.hold) {
      setDone();
    } else {
      _next();
    }
    return true;
  }

  /// The set is done: rest, unless that was the very last set.
  void setDone() {
    setsDone[current.id] = (setsDone[current.id] ?? 0) + 1;
    if (isLastSet && isLastItem) {
      stage = Stage.finished;
      return;
    }
    if (current.restSeconds > 0) {
      stage = Stage.rest;
      remaining = current.restSeconds;
    } else {
      _next();
    }
  }

  void addRest(int seconds) {
    if (stage == Stage.rest) remaining = (remaining + seconds).clamp(0, 600);
  }

  void skipRest() {
    if (stage == Stage.rest) _next();
  }

  /// Moves on to the next exercise without finishing this one.
  void skipExercise() {
    if (isLastItem) {
      stage = Stage.finished;
      return;
    }
    item++;
    set = 1;
    stage = Stage.exercise;
  }

  void _next() {
    if (isLastSet) {
      if (isLastItem) {
        stage = Stage.finished;
        return;
      }
      item++;
      set = 1;
    } else {
      set++;
    }
    stage = Stage.exercise;
  }

  WatchFinished result(DateTime now, String id) {
    final h = heartSummary(heart);
    return WatchFinished(
      id: id,
      date: now,
      minutes: (now.difference(started).inSeconds / 60).ceil(),
      setsDone: Map.of(setsDone),
      person: session.person,
      heartAvg: h.avg,
      heartMax: h.max,
    );
  }
}
