import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/storage.dart';
import 'state/providers.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Show readable errors instead of a blank screen, so problems can be reported.
      ErrorWidget.builder = (details) => _ErrorPanel(
        error: details.exceptionAsString(),
        stack: details.stack?.toString() ?? '',
      );

      final Storage storage;
      try {
        storage = await Storage.open();
      } catch (e, s) {
        runApp(StartupErrorApp(error: e.toString(), stack: s.toString()));
        return;
      }

      runApp(
        ProviderScope(
          overrides: [storageProvider.overrideWithValue(storage)],
          child: const AiExerciseApp(),
        ),
      );
    },
    (error, stack) {
      debugPrint('Uncaught error: $error\n$stack');
    },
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
