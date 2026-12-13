import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/sms.dart';
import '../../state/extra_providers.dart';
import '../../state/providers.dart';
import '../safety/recovery_widgets.dart';

/// Settings for the "I'm exercising alone" check.
class AloneCheckScreen extends ConsumerWidget {
  const AloneCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(aloneCheckPrefsProvider);
    final p = ref.watch(activeProfileProvider);
    if (p == null) return const Scaffold();
    final info = readEmergencyInfo(ref, p.id);
    final notifier = ref.read(aloneCheckPrefsProvider.notifier);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Exercising alone')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'If a workout or walk runs much longer than planned, the phone asks "Are you OK?" with a loud alert. '
            'If nobody taps "I\'m OK", it can send a text to your emergency contact.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('Check on me when I exercise'),
            subtitle: const Text('For app workouts, walks, runs and rides'),
            value: prefs.on,
            onChanged: (v) => notifier.set(prefs.copyWith(on: v)),
          ),
          ListTile(
            title: const Text('Ask after the planned time plus'),
            subtitle: Text('${prefs.graceMinutes} minutes'),
            trailing: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 10, label: Text('10')),
                ButtonSegment(value: 15, label: Text('15')),
                ButtonSegment(value: 30, label: Text('30')),
              ],
              selected: {prefs.graceMinutes},
              onSelectionChanged: (s) => notifier.set(prefs.copyWith(graceMinutes: s.first)),
            ),
          ),
          SwitchListTile(
            title: const Text('Text my emergency contact if I don\'t answer'),
            subtitle: Text(
              info.phone.isEmpty
                  ? 'Add a phone number in Emergency info first'
                  : 'Sends a text to ${info.contact.isEmpty ? info.phone : '${info.contact} (${info.phone})'} '
                        'after ${prefs.answerSeconds} seconds with no answer. Normal text charges apply.',
            ),
            value: prefs.sms && info.phone.isNotEmpty,
            onChanged: info.phone.isEmpty || !prefs.on
                ? null
                : (v) async {
                    if (v && !await Sms.requestPermission()) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Texting needs your OK in Android\'s permission box.')),
                        );
                      }
                      return;
                    }
                    await notifier.set(prefs.copyWith(sms: v));
                  },
          ),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Emergency info'),
            subtitle: Text(info.phone.isEmpty ? 'No contact yet' : 'Contact: ${info.contact} ${info.phone}'.trim()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EmergencyInfoScreen())),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Try it: ask me in 10 seconds'),
            onPressed: () => ref.read(aloneGuardProvider.notifier).practice(),
          ),
          const SizedBox(height: 16),
          Text(
            'Good to know: this works while the app is running (during a session it is). If the phone is switched '
            'off, out of battery or has no signal, nothing can be sent. It does not replace a fall alarm or your '
            'watch\'s own fall detection.',
            style: text.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Shown over every screen while the "Are you OK?" alarm is on.
class AloneAlarmOverlay extends ConsumerStatefulWidget {
  const AloneAlarmOverlay({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AloneAlarmOverlay> createState() => _AloneAlarmOverlayState();
}

class _AloneAlarmOverlayState extends ConsumerState<AloneAlarmOverlay> {
  Timer? _loop;
  final _tts = FlutterTts();

  void _startLoop() {
    _loop ??= Timer.periodic(const Duration(seconds: 4), (_) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
      quietly(_tts.speak('Are you OK? Tap I am OK on the screen.'));
      if (mounted) setState(() {});
    });
  }

  void _stopLoop() {
    _loop?.cancel();
    _loop = null;
    quietly(_tts.stop());
  }

  @override
  void dispose() {
    _stopLoop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(aloneGuardProvider);
    if (!s.alarming) {
      _stopLoop();
      return widget.child;
    }
    _startLoop();
    final prefs = ref.watch(aloneCheckPrefsProvider);
    final p = ref.watch(activeProfileProvider);
    final info = p == null ? null : readEmergencyInfo(ref, p.id);
    final scheme = Theme.of(context).colorScheme;
    final left = prefs.answerSeconds - DateTime.now().difference(s.alarmSince!).inSeconds;
    final practice = s.what == 'practice';
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            color: scheme.errorContainer,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Icon(Icons.notifications_active_outlined, size: 64, color: scheme.onErrorContainer),
                    Text(
                      'Are you OK?',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(color: scheme.onErrorContainer),
                    ),
                    Text(
                      practice
                          ? 'This is a practice. In a real check, a text could be sent if nobody answers.'
                          : switch (s.smsResult) {
                              true =>
                                'A text was sent to ${info?.contact.isNotEmpty == true ? info!.contact : info?.phone}.',
                              false => 'The text could not be sent. Call someone if you need help.',
                              null when prefs.sms && (info?.phone.isNotEmpty ?? false) =>
                                'If nobody answers, a text goes to ${info!.contact.isNotEmpty ? info.contact : info.phone} '
                                    'in ${left.clamp(0, 999)} seconds.',
                              null => 'Your session has gone on much longer than planned.',
                            },
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onErrorContainer),
                    ),
                    SizedBox(
                      height: 72,
                      child: FilledButton(
                        onPressed: () => ref.read(aloneGuardProvider.notifier).ok(),
                        child: const Text('I\'m OK', style: TextStyle(fontSize: 24)),
                      ),
                    ),
                    if (info != null && info.phone.isNotEmpty)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
                        icon: const Icon(Icons.call),
                        label: Text('Call ${info.contact.isEmpty ? info.phone : info.contact}'),
                        onPressed: () => launchUrl(Uri(scheme: 'tel', path: info.phone)),
                      ),
                    TextButton(
                      onPressed: () => ref.read(aloneGuardProvider.notifier).stop(),
                      child: Text('I\'m done exercising', style: TextStyle(color: scheme.onErrorContainer)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Starts the alone check for a session, if switched on. Call [aloneStop] when the session screen closes.
void aloneStart(WidgetRef ref, {required Duration expected, required String what}) =>
    ref.read(aloneGuardProvider.notifier).start(expected: expected, what: what);

void aloneStop(WidgetRef ref) => ref.read(aloneGuardProvider.notifier).stop();

/// Words for the session kind, used in the text message.
String aloneWhat(String kind) => switch (kind) {
  'cardio' => 'a walk, run or ride',
  _ => 'a workout',
};

/// Default length used when a session doesn't know its own.
const aloneDefaultSession = Duration(minutes: 45);
