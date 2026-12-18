import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/notifications.dart';
import '../../core/scroll_swap_channel.dart';
import '../../domain/micro_workouts.dart';
import '../../domain/plan_builder.dart';
import '../../domain/scroll_swap.dart';
import '../../state/providers.dart';
import '../../state/scroll_swap_provider.dart';

/// "Swap scrolling for moves": one-tap quick moves, the scroll-break nudge and swap-moment reminders.
class ScrollSwapScreen extends ConsumerStatefulWidget {
  const ScrollSwapScreen({super.key});

  @override
  ConsumerState<ScrollSwapScreen> createState() => _ScrollSwapScreenState();
}

class _ScrollSwapScreenState extends ConsumerState<ScrollSwapScreen> with WidgetsBindingObserver {
  late Future<bool> _access = ScrollSwapChannel.instance.hasUsageAccess();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from phone Settings: check usage access again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _access = ScrollSwapChannel.instance.hasUsageAccess());
      ref.read(scrollSwapProvider.notifier).sync();
    }
  }

  ScrollSwapNotifier get _n => ref.read(scrollSwapProvider.notifier);

  Future<bool> _notificationsOk() async {
    if (await Reminders.instance.requestPermission()) return true;
    // Null means the app can't tell (no notification support here), so don't block the setting.
    if (await Reminders.instance.enabled() == null) return true;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notifications are off for this app. You can allow them in phone Settings.')),
      );
    }
    return false;
  }

  Future<void> _turnNudge(bool on, ScrollSwapPrefs p) async {
    if (!on) return _n.set(p.copyWith(nudgeOn: false));
    if (!await _notificationsOk()) return;
    await _n.set(p.copyWith(nudgeOn: true));
    if (!await ScrollSwapChannel.instance.hasUsageAccess() && mounted) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('One more step'),
          content: const Text(
            'To notice long scrolling, the app needs "Usage access". It only sees which app is on screen, '
            'checks it on this phone every 15 minutes, and saves nothing about it.\n\n'
            'On the next screen, tap AI Exercise and turn on "Permit usage access".',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open phone settings')),
          ],
        ),
      );
      if (go == true) await ScrollSwapChannel.instance.openUsageAccess();
    }
  }

  Future<int?> _pickTime(int minutes) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _toggleMoment(SwapMoment preset, bool on, ScrollSwapPrefs p) async {
    if (on && !await _notificationsOk()) return;
    final rest = [
      for (final m in p.moments)
        if (m.id != preset.id) m,
    ];
    await _n.set(p.copyWith(moments: on ? [...rest, preset] : rest));
  }

  Future<void> _chooseApps(ScrollSwapPrefs p) async {
    final apps = await ScrollSwapChannel.instance.recentApps();
    if (!mounted) return;
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _AppPicker(apps: apps, chosen: p.apps),
    );
    if (picked != null) await _n.set(p.copyWith(apps: picked));
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(scrollSwapProvider);
    final profile = ref.watch(activeProfileProvider);
    final blocked = ref.watch(planProvider)?.blocked ?? false;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final suits = profile == null ? null : suitsPerson(profile);
    final swaps = p.swapsThisWeek(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Swap scrolling for moves')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Turn a few minutes of phone scrolling into a quick move. Everything here stays on this phone.',
            style: text.bodyLarge,
          ),
          if (swaps > 0) ...[
            const SizedBox(height: 8),
            Text('$swaps scroll swap${swaps == 1 ? '' : 's'} this week. Nice.', style: text.titleMedium),
          ],
          if (blocked)
            Card(
              color: scheme.errorContainer,
              margin: const EdgeInsets.only(top: 12),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Workouts are on hold until your doctor\'s OK, so nudges and reminders are paused too.'),
              ),
            ),
          const SizedBox(height: 16),
          Text('Quick moves', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'One tap and go. Each move runs on a timer, so you don\'t need to touch the phone.',
            style: text.bodyMedium,
          ),
          for (final w in microWorkouts)
            if (suits == null || microFits(w, suits))
              ListTile(
                leading: Icon(w.noGetUp ? Icons.weekend_outlined : Icons.bolt_outlined),
                title: Text('${w.title} · ${microLengthLabel(suits == null ? 0 : microSeconds(w, suits))}'),
                subtitle: Text(w.blurb),
                trailing: const Icon(Icons.play_arrow_rounded),
                onTap: blocked ? null : () => context.push('/micro/${w.id}'),
              ),
          const SizedBox(height: 4),
          ExpansionTile(
            leading: const Icon(Icons.widgets_outlined),
            title: const Text('Start from your home screen or lock screen'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Home screen widget: touch and hold an empty space on your home screen, tap Widgets, find '
                'AI Exercise and drag "Swap a scroll for a move" onto the screen. It has 1 min, 2 min and Sofa buttons.\n\n'
                'Quick Settings tile (works from the lock screen too): swipe down twice from the top of the screen, '
                'tap the pencil, and drag "2-minute move" into your tiles.\n\n'
                'App shortcut: touch and hold the AI Exercise icon and tap "2-min move".',
              ),
            ],
          ),
          const Divider(height: 32),
          Text('Scroll-break nudge', style: text.titleLarge),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Nudge me after long scrolling'),
            subtitle: Text(
              'After about ${p.nudgeAfter} minutes nearly nonstop in social or video apps, you get one kind '
              'notification offering a 2-minute move. At most ${p.maxPerDay} a day.',
            ),
            value: p.nudgeOn,
            onChanged: blocked ? null : (v) => _turnNudge(v, p),
          ),
          if (p.nudgeOn) ...[
            FutureBuilder<bool>(
              future: _access,
              builder: (context, snap) => snap.data == false
                  ? ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.warning_amber_rounded, color: scheme.error),
                      title: const Text('Usage access is off'),
                      subtitle: const Text(
                        'The nudge can\'t see when you\'re scrolling. Tap, then turn on "Permit usage access" for '
                        'AI Exercise.',
                      ),
                      onTap: ScrollSwapChannel.instance.openUsageAccess,
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 8),
            Text('Nudge after', style: text.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in ScrollSwapPrefs.nudgeChoices)
                  ChoiceChip(
                    label: Text('$m min'),
                    selected: p.nudgeAfter == m,
                    onSelected: (_) => _n.set(p.copyWith(nudgeAfter: m)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Most nudges a day', style: text.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in const [1, 2, 3, 5])
                  ChoiceChip(
                    label: Text('$n'),
                    selected: p.maxPerDay == n,
                    onSelected: (_) => _n.set(p.copyWith(maxPerDay: n)),
                  ),
              ],
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bedtime_outlined),
              title: const Text('Quiet time'),
              subtitle: Text(
                p.quietFrom == p.quietTo
                    ? 'None'
                    : 'No nudges from ${_fmt(context, p.quietFrom)} to ${_fmt(context, p.quietTo)}',
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final from = await _pickTime(p.quietFrom);
                if (from == null || !mounted) return;
                final to = await _pickTime(p.quietTo);
                if (to == null) return;
                await _n.set(p.copyWith(quietFrom: from, quietTo: to));
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.apps_outlined),
              title: const Text('Which apps count'),
              subtitle: Text(
                p.apps.isEmpty
                    ? 'Automatic: social, video and news apps'
                    : '${p.apps.length} app${p.apps.length == 1 ? '' : 's'} you picked',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _chooseApps(p),
            ),
            Text(
              'The phone checks every 15 minutes, so a nudge can come up to 15 minutes after the time you set. '
              'If nudges don\'t arrive, set battery use for AI Exercise to "Unrestricted" in phone Settings > Apps.',
              style: text.bodySmall,
            ),
          ],
          const Divider(height: 32),
          Text('Swap moments', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Pick the times you usually reach for your phone. You get a reminder then, with a move you can do '
            'right where you are, sitting or lying down.',
            style: text.bodyMedium,
          ),
          for (final preset in presetMoments) ...[
            Builder(
              builder: (context) {
                final mine = p.moments.where((m) => m.id == preset.id).firstOrNull;
                final w = microWorkoutById(preset.microId);
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(preset.label),
                  subtitle: Text(
                    mine == null
                        ? '${_fmt(context, preset.minutes)} · ${w?.title ?? ''}'
                        : '${_fmt(context, mine.minutes)} · ${w?.title ?? ''}. Tap the time to change it.',
                  ),
                  value: mine != null,
                  onChanged: blocked ? null : (v) => _toggleMoment(preset, v, p),
                );
              },
            ),
            if (p.moments.any((m) => m.id == preset.id))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.schedule),
                  label: Text('Change time for "${preset.label}"'),
                  onPressed: () async {
                    final mine = p.moments.firstWhere((m) => m.id == preset.id);
                    final t = await _pickTime(mine.minutes);
                    if (t == null) return;
                    await _n.set(
                      p.copyWith(moments: [for (final m in p.moments) m.id == preset.id ? m.copyWith(minutes: t) : m]),
                    );
                  },
                ),
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

String _fmt(BuildContext context, int minutes) => TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

/// Ticks for the apps that count as scrolling. Starts from the person's list, or the automatic guess.
class _AppPicker extends StatefulWidget {
  const _AppPicker({required this.apps, required this.chosen});
  final List<RecentApp> apps;
  final Set<String> chosen;

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  late final Set<String> _picked = widget.chosen.isNotEmpty
      ? {...widget.chosen}
      : {
          for (final a in widget.apps)
            if (a.scroll) a.package,
        };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text('Which apps count as scrolling?', style: text.titleLarge),
          const SizedBox(height: 4),
          if (widget.apps.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No apps to show yet. Turn on usage access first, or check back after using your phone.'),
            )
          else ...[
            const Text('Your most-used apps this week. Ticked apps count toward the nudge.'),
            for (final a in widget.apps)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(a.label),
                subtitle: Text('About ${a.minutesPerDay} min a day'),
                value: _picked.contains(a.package),
                onChanged: (v) => setState(() => v == true ? _picked.add(a.package) : _picked.remove(a.package)),
              ),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.pop(context, _picked), child: const Text('Save')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, <String>{}),
            child: const Text('Use automatic (social, video and news apps)'),
          ),
        ],
      ),
    );
  }
}
