import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:watch_connectivity/watch_connectivity.dart';

import '../domain/watch_protocol.dart';

/// Talks to the AI Exercise app on a Wear OS watch (Pixel Watch) over the phone-watch connection. Nothing goes
/// over the internet: Google's Wearable Data Layer carries it between the paired phone and watch only.
class WatchLink {
  WatchLink();

  static bool get supported => !kIsWeb && Platform.isAndroid;

  WatchConnectivity? _w;
  WatchConnectivity get _watch => _w ??= WatchConnectivity();

  /// Puts today's session where the watch app reads it. Quietly does nothing without a watch.
  Future<void> sendSession(WatchSession s) async {
    if (!supported) return;
    try {
      await _watch.updateApplicationContext({'session': jsonEncode(s.toJson())});
    } catch (_) {}
  }

  /// Asks the watch app, if it's open, to buzz: 'rep' (one short buzz) or 'tip' (two longer ones). Messages go
  /// only to a connected watch and are dropped when none is there. Quietly does nothing without a watch.
  Future<void> buzz(String kind) async {
    if (!supported) return;
    try {
      await _watch.sendMessage({'buzz': kind});
    } catch (_) {}
  }

  /// Sessions the watch has said it finished, from what it last sent plus anything it sends from now on.
  Stream<List<WatchFinished>> finished() async* {
    if (!supported) return;
    try {
      for (final c in await _watch.receivedApplicationContexts) {
        yield parseFinished(c);
      }
    } catch (_) {}
    try {
      yield* _watch.contextStream.map(parseFinished);
    } catch (_) {}
  }
}

List<WatchFinished> parseFinished(Map<String, dynamic> context) {
  final raw = context['finished'];
  if (raw is! String) return const [];
  try {
    final list = jsonDecode(raw);
    if (list is! List) return const [];
    return [for (final j in list) ?WatchFinished.fromJson(j)];
  } catch (_) {
    return const [];
  }
}

/// Decides when the camera form check buzzes the watch: every counted rep, and a form tip at most once every
/// 6 seconds (a new tip may come after 2.5 seconds), like the spoken tips.
class WatchBuzzer {
  WatchBuzzer(this.send);
  final void Function(String kind) send;
  String? _lastTip;
  DateTime _lastTipAt = DateTime.fromMillisecondsSinceEpoch(0);

  void rep() => send('rep');

  void tip(String cue, DateTime now) {
    final since = now.difference(_lastTipAt);
    if (cue == _lastTip && since.inSeconds < 6) return;
    if (since.inMilliseconds < 2500) return;
    _lastTip = cue;
    _lastTipAt = now;
    send('tip');
  }
}
