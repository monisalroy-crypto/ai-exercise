import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'domain/food_library.dart';
import 'core/storage.dart';
import 'state/providers.dart';
import 'features/library/exercise_media.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Show readable errors instead of a blank screen, so problems can be reported.
      ErrorWidget.builder = (details) =>
          _ErrorPanel(error: details.exceptionAsString(), stack: details.stack?.toString() ?? '');

      await _start(Storage.open);
    },
    (error, stack) {
      debugPrint('Uncaught error: $error\n$stack');
    },
  );
}

Future<void> _start(Future<Storage> Function() open) async {
  final Storage storage;
  try {
    storage = await open();
  } on StorageProblem catch (p) {
    runApp(StorageProblemApp(problem: p));
    return;
  } catch (e, s) {
    runApp(StartupErrorApp(error: e.toString(), stack: s.toString()));
    return;
  }
  // One-off: encrypt progress photos saved by versions before photo encryption. Done before the app starts so
  // nothing else writes the same data at the same time. Usually there are none, so this is instant.
  try {
    await storage.encryptOldPhotos();
  } catch (_) {}
  runApp(ProviderScope(overrides: [storageProvider.overrideWithValue(storage)], child: const AiExerciseApp()));
  unawaited(loadWorldFoods());
  unawaited(loadExerciseVideos());
}

/// Explains a storage problem and lets the person choose: try again, or (for
/// unreadable data) start fresh while keeping the old file.
class StorageProblemApp extends StatelessWidget {
  const StorageProblemApp({super.key, required this.problem});
  final StorageProblem problem;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Can\'t open your data')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(problem.message, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => _start(Storage.open), child: const Text('Try again')),
            if (problem.kind == StorageProblemKind.unreadable) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Start fresh?'),
                      content: const Text(
                        'The app will start empty. Your old data file stays on the phone in case it can be recovered.',
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start fresh')),
                      ],
                    ),
                  );
                  if (ok == true) await _start(Storage.startFreshKeepingOldCopy);
                },
                child: const Text('Start fresh (keeps the old file)'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Shown if the app can't start, with the details to send to the developer.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.error, required this.stack});
  final String error;
  final String stack;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      appBar: AppBar(title: const Text('AI Exercise could not start')),
      body: _ErrorPanel(error: error, stack: stack),
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.error, required this.stack});
  final String error;
  final String stack;

  @override
  Widget build(BuildContext context) {
    final report = 'Error: $error\n\n$stack';
    return Material(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Something went wrong. Tap "Copy details" and paste them to Claude so it can be fixed.',
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Copy details'),
              onPressed: () => Clipboard.setData(ClipboardData(text: report)),
            ),
            const SizedBox(height: 12),
            SelectableText(report, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
