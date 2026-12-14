import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:watch_connectivity/watch_connectivity.dart';

import 'heart.dart';
import 'protocol.dart';
import 'tile.dart';
import 'workout.dart';

void main() => runApp(const WatchApp());

class WatchApp extends StatelessWidget {
  const WatchApp({super.key, this.link, this.heart});

  /// Replaced in tests.
  final WatchData? link;
  final HeartSource? heart;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AI Exercise',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D6B), brightness: Brightness.dark),
      scaffoldBackgroundColor: Colors.black,
      visualDensity: VisualDensity.compact,
    ),
    home: HomeScreen(link: link ?? PhoneData(), heart: heart ?? WatchHeart()),
  );
}

/// Where the watch gets today's session and sends finished ones.
abstract class WatchData {
  Future<WatchSession?> session();
  Stream<WatchSession?> sessions();
  Future<void> sendFinished(WatchFinished f);

  /// 'rep' or 'tip' from the phone's camera form check, while this app is open.
  Stream<String> buzzes() => const Stream.empty();
}

/// The real link to the phone app over the Wear OS data connection.
class PhoneData implements WatchData {
  final _w = WatchConnectivity();

  WatchSession? _parse(Map<String, dynamic> c) {
    final raw = c['session'];
    if (raw is! String) return null;
    try {
      return WatchSession.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<WatchSession?> session() async {
    try {
      for (final c in await _w.receivedApplicationContexts) {
        if (_parse(c) case final s?) return s;
      }
    } catch (_) {}
    return null;
  }

  @override
  Stream<WatchSession?> sessions() => _w.contextStream.map(_parse);

  @override
  Stream<String> buzzes() =>
      _w.messageStream.map((m) => m['buzz']).where((k) => k == 'rep' || k == 'tip').cast<String>();

  @override
  Future<void> sendFinished(WatchFinished f) async {
    // Keep the last 20, so a session finished while the phone was away still arrives later.
    var list = <Object?>[];
    try {
      final raw = (await _w.applicationContext)['finished'];
      if (raw is String) list = jsonDecode(raw) as List<Object?>;
    } catch (_) {}
    list = [...list, f.toJson()];
    if (list.length > 20) list = list.sublist(list.length - 20);
    try {
      await _w.updateApplicationContext({'finished': jsonEncode(list)});
    } catch (_) {}
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.link, this.heart = const NoHeart()});
  final WatchData link;
  final HeartSource heart;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  WatchSession? _session;
  bool _loading = true;
  StreamSubscription<WatchSession?>? _sub;
  StreamSubscription<String>? _buzzSub;

  @override
  void initState() {
    super.initState();
    widget.link.session().then((s) {
      if (mounted) {
        setState(() {
          _session = s;
          _loading = false;
        });
      }
      if (s != null) updateTile(s);
    });
    try {
      _sub = widget.link.sessions().listen((s) {
        if (s == null) return;
        updateTile(s);
        if (mounted) setState(() => _session = s);
      });
    } catch (_) {}
    try {
      _buzzSub = widget.link.buzzes().listen(buzzFor, onError: (_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _sub?.cancel();
    _buzzSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final today = s != null && s.day == dayKey(DateTime.now());
    return Round(
      children: [
        if (_loading)
          const CircularProgressIndicator()
        else if (s == null || !today) ...[
          const Icon(Icons.phone_android, size: 28),
          const Text('Open AI Exercise on your phone to send today\'s session.', textAlign: TextAlign.center),
        ] else if (s.items.isEmpty) ...[
          Text(s.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const Text('Nothing to do today. Enjoy the rest.', textAlign: TextAlign.center),
        ] else ...[
          Text('Today', style: Theme.of(context).textTheme.labelMedium),
          Text(s.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          Text('${s.items.length} exercises', style: Theme.of(context).textTheme.bodySmall),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => WorkoutScreen(session: s, link: widget.link, heart: widget.heart),
              ),
            ),
            child: const Text('Start'),
          ),
        ],
      ],
    );
  }
}

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key, required this.session, required this.link, this.heart = const NoHeart()});
  final WatchSession session;
  final WatchData link;
  final HeartSource heart;

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  late final WatchWorkout _w = WatchWorkout(widget.session);
  Timer? _timer;
  StreamSubscription<int>? _heartSub;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _keepScreenOn(true);
    try {
      _heartSub = widget.heart.readings().listen((b) {
        if (_w.stage != Stage.finished) _w.heart.add(b);
      }, onError: (_) {});
    } catch (_) {}
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_w.tick()) _buzz();
      if (_w.stage == Stage.finished) _finish();
      if (mounted) setState(() {});
    });
  }

  void _keepScreenOn(bool on) {
    try {
      on ? WakelockPlus.enable() : WakelockPlus.disable();
    } catch (_) {}
  }

  void _buzz() {
    HapticFeedback.heavyImpact();
    Future.delayed(const Duration(milliseconds: 300), HapticFeedback.heavyImpact);
  }

  void _act(void Function() f) {
    setState(f);
    if (_w.stage == Stage.finished) _finish();
  }

  Future<void> _finish() async {
    if (_sent) return;
    _sent = true;
    _timer?.cancel();
    _heartSub?.cancel();
    _keepScreenOn(false);
    if (_w.setsDone.isEmpty) return;
    updateTile(widget.session, done: true);
    final now = DateTime.now();
    await widget.link.sendFinished(_w.result(now, '${now.millisecondsSinceEpoch}-${math.Random().nextInt(1 << 20)}'));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _heartSub?.cancel();
    _keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final w = _w;
    return switch (w.stage) {
      Stage.finished => Round(
        children: [
          const Icon(Icons.check_circle, size: 32),
          Text('Well done', style: text.titleMedium),
          Text(
            w.setsDone.isEmpty
                ? 'Nothing logged.'
                : [
                    if (heartSummary(w.heart).avg case final a?) 'Average heart rate $a.',
                    'Sent to your phone. Any pain? Note it there.',
                  ].join(' '),
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      ),
      Stage.rest => Round(
        children: [
          Text('Rest', style: text.labelMedium),
          ?_heartLine(text),
          Text('${w.remaining}', style: text.displaySmall),
          Text(
            w.isLastSet ? 'Next: ${widget.session.items[w.item + 1].name}' : 'Next: set ${w.set + 1}',
            textAlign: TextAlign.center,
            style: text.bodySmall,
            maxLines: 2,
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(onPressed: () => _act(() => w.addRest(15)), child: const Text('+15 s')),
              TextButton(onPressed: () => _act(w.skipRest), child: const Text('Skip')),
            ],
          ),
        ],
      ),
      Stage.hold => Round(
        children: [
          Text(w.current.name, textAlign: TextAlign.center, style: text.titleSmall, maxLines: 2),
          Text('${w.remaining}', style: text.displaySmall),
          Text('Hold', style: text.labelMedium),
          TextButton(onPressed: () => _act(w.setDone), child: const Text('Done early')),
        ],
      ),
      Stage.exercise => Round(
        children: [
          Text('${w.item + 1} of ${widget.session.items.length}', style: text.labelSmall),
          ?_heartLine(text),
          Text(w.current.name, textAlign: TextAlign.center, style: text.titleMedium, maxLines: 2),
          Text(w.setLine, textAlign: TextAlign.center, style: text.bodySmall),
          if (w.current.seconds != null)
            FilledButton(onPressed: () => _act(w.startHold), child: Text('Start ${w.current.seconds} s'))
          else
            FilledButton(onPressed: () => _act(w.setDone), child: const Text('Set done')),
          TextButton(onPressed: () => _act(w.skipExercise), child: const Text('Skip exercise')),
        ],
      ),
    };
  }
}

/// Small heart-rate line, or null before the first reading.
extension on _WorkoutScreenState {
  Widget? _heartLine(TextTheme text) {
    final b = _w.lastHeart;
    if (b == null) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        const Icon(Icons.favorite, size: 14, color: Colors.redAccent, semanticLabel: 'Heart rate'),
        Text('$b', style: text.labelMedium),
      ],
    );
  }
}

/// Keeps content inside the round screen: centred, with room at the curved edges.
class Round extends StatelessWidget {
  const Round({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: LayoutBuilder(
      builder: (context, c) {
        final inset = math.min(c.maxWidth, c.maxHeight) * 0.12;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: inset, vertical: inset / 2),
          child: Center(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: children),
            ),
          ),
        );
      },
    ),
  );
}
