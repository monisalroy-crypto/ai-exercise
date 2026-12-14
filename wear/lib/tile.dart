import 'package:flutter/services.dart';

import 'protocol.dart';

/// The words on the "AI Exercise today" watch tile. The tile itself is native (TodayTileService.kt) and shows
/// these only on the [day] they were written; on another day it asks for the phone app to be opened.
({String day, String title, String line}) tileText(WatchSession s, {required bool done}) {
  if (done) return (day: s.day, title: 'Done today', line: 'Well done. ${s.title} is saved on your phone.');
  if (s.items.isEmpty) return (day: s.day, title: 'Rest day', line: 'Nothing to do today. Enjoy the rest.');
  final n = s.items.length;
  return (day: s.day, title: s.title, line: '$n exercise${n == 1 ? '' : 's'}. Tap to start.');
}

const _channel = MethodChannel('ai_exercise/tile');

/// Saves the tile's words and asks the watch to redraw it. Fails quietly (tests, or an older watch).
Future<void> updateTile(WatchSession s, {bool done = false}) async {
  final t = tileText(s, done: done);
  try {
    await _channel.invokeMethod<void>('update', {'day': t.day, 'title': t.title, 'line': t.line});
  } catch (_) {}
}
