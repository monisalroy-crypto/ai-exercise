import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';

/// A short, plain-language tour for people new to fitness apps.
class WelcomeTourScreen extends ConsumerStatefulWidget {
  const WelcomeTourScreen({super.key});

  @override
  ConsumerState<WelcomeTourScreen> createState() => _WelcomeTourScreenState();
}

const _pages = [
  (
    Icons.play_circle_outline,
    'Press Start once a day',
    'On the Today screen, press the big Start button. The app shows one exercise at a time, '
        'with a picture, a timer and simple steps. You just follow along.',
  ),
  (
    Icons.sentiment_satisfied_outlined,
    'Tell it how you feel',
    'Before you start, tap how you feel. After each exercise, say if it was easy or hard. '
        'The app makes things lighter on tired days.',
  ),
  (
    Icons.health_and_safety_outlined,
    'Stop if anything hurts',
    'The red heart button at the top is always there. Tap it if you feel chest pain, dizziness '
        'or sharp pain. It shows what to do and keeps your plan gentle.',
  ),
  (
    Icons.insights_outlined,
    'Watch yourself improve',
    'The Progress tab shows your week, your streak and your body photos side by side. '
        'Missing a day is fine. Your streak forgives one missed day a week.',
  ),
];

class _WelcomeTourScreenState extends ConsumerState<WelcomeTourScreen> {
  final _controller = PageController();
  int _page = 0;

  Future<void> _finish() async {
    await ref.read(storageProvider).write('seenTour', true);
    ref.invalidate(seenTourProvider);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final last = _page == _pages.length - 1;
    return Scaffold(
      appBar: AppBar(
        actions: [TextButton(onPressed: _finish, child: const Text('Skip'))],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (icon, title, body) in _pages)
                    // Scrolls when big text makes a page taller than the screen.
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 56,
                              backgroundColor: scheme.secondaryContainer,
                              child: Icon(icon, size: 56, color: scheme.onSecondaryContainer),
                            ),
                            const SizedBox(height: 32),
                            Text(title, style: text.headlineMedium, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            Text(
                              body,
                              style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  Container(
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? scheme.primary : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: last
                      ? _finish
                      : () => _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                  child: Text(last ? 'Got it, let\'s start' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final seenTourProvider = Provider<bool>((ref) => ref.watch(storageProvider).read<bool>('seenTour') ?? false);

/// What each tab is for, in plain words.
const tabHelp = [
  (
    'Today',
    [
      'Press the big Start button to do today\'s workout. The app guides you step by step.',
      'Short on time? Use the 5-minute version or a quick 1-minute move.',
      'Everything else the app can do is in the Explore tab at the bottom.',
      'Rest days are part of the plan. They help your body get stronger.',
    ],
  ),
  (
    'My plan',
    [
      'Your exercises for each day of the week, made for your age, goals, equipment and any injuries.',
      'Tap an exercise to see a moving picture and steps. You can swap it for a different one.',
      'To change your goals or equipment, open Settings (the gear) and tap the pencil next to your name.',
    ],
  ),
  (
    'Food',
    [
      'Tap Add food and type what you ate. The app adds up your day.',
      'The numbers are a guide, not a rule. Any healthy choice is a win.',
    ],
  ),
  (
    'Progress',
    [
      'See how many days you moved this week and your streak. One missed day a week won\'t break it.',
      'The guideline bars show how close you are to the health guidelines for your age.',
      'Body progress lets you compare your photos from any two dates.',
    ],
  ),
  (
    'Explore',
    [
      'Everything the app can do, in groups. Tap a square to open it.',
      'Not sure where something is? Type a word in the search box, like "knee", "walk" or "doctor".',
      'Kids see games first. Things only for adults stay hidden for children.',
    ],
  ),
];

Future<void> showTabHelp(BuildContext context, int tab) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) {
    final (title, lines) = tabHelp[tab];
    final text = Theme.of(ctx).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How the $title screen works', style: text.titleLarge),
              const SizedBox(height: 12),
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.check_circle_outline, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(l, style: text.bodyLarge)),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.slideshow_outlined),
                label: const Text('Watch the 30-second tour again'),
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push('/welcome');
                },
              ),
            ],
          ),
        ),
      ),
    );
  },
);
