import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/on_device_ai.dart';
import '../../domain/week_story.dart';
import '../../state/providers.dart';

/// "Your week in plain words": the plain facts always, plus a friendly rewording by Gemini Nano on phones that have
/// it. Everything stays on the phone.
class WeekStoryScreen extends ConsumerStatefulWidget {
  const WeekStoryScreen({super.key});

  @override
  ConsumerState<WeekStoryScreen> createState() => _WeekStoryScreenState();
}

class _WeekStoryScreenState extends ConsumerState<WeekStoryScreen> {
  AiStatus? _status;
  String? _story;
  bool _working = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    OnDeviceAi.status().then((s) {
      if (mounted) setState(() => _status = s);
    });
  }

  WeekFacts? _facts() {
    final p = ref.read(activeProfileProvider);
    if (p == null) return null;
    return weekFacts(
      profile: p,
      logs: ref.read(allActivityProvider),
      pain: ref.read(painProvider),
      wins: ref.read(winsProvider),
      now: DateTime.now(),
    );
  }

  Future<void> _write() async {
    final f = _facts();
    if (f == null) return;
    setState(() {
      _working = true;
      _failed = false;
    });
    final answer = checkStory(await OnDeviceAi.generate(weekPrompt(f)), f);
    if (!mounted) return;
    setState(() {
      _working = false;
      _story = answer;
      _failed = answer == null;
    });
  }

  Future<void> _download() async {
    setState(() => _status = AiStatus.downloading);
    final ok = await OnDeviceAi.download();
    if (!mounted) return;
    setState(() => _status = ok ? AiStatus.available : AiStatus.downloadable);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(allActivityProvider);
    final f = _facts();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Your week in plain words')),
      body: f == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Text('The last 7 days', style: text.titleMedium),
                        for (final l in f.lines) Text(l, style: text.bodyLarge),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_story != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Text('Written by the phone\'s own AI', style: text.titleMedium),
                          Text(_story!, style: text.bodyLarge),
                          Text(
                            'It only rewords the facts above. Check them if anything sounds wrong.',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_failed) const Text('The phone\'s AI could not write this one. The facts above are all there is.'),
                const SizedBox(height: 12),
                switch (_status) {
                  null => const LinearProgressIndicator(),
                  AiStatus.available => FilledButton.icon(
                    onPressed: _working ? null : _write,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(_working ? 'Writing...' : 'Say it in friendly words'),
                  ),
                  AiStatus.downloadable => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      const Text(
                        'This phone can run Google\'s on-device AI (Gemini Nano). It needs a one-off download by '
                        'Android, then works with no internet. Nothing about you is sent anywhere.',
                      ),
                      OutlinedButton(onPressed: _download, child: const Text('Download the on-device AI')),
                    ],
                  ),
                  AiStatus.downloading => const Text(
                    'Android is downloading the on-device AI. Come back in a little while.',
                  ),
                  AiStatus.unavailable => Text(
                    'This phone does not have Google\'s on-device AI, so you see the plain facts only.',
                    style: text.bodySmall,
                  ),
                },
              ],
            ),
    );
  }
}
