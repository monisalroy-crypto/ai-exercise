import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/plan_builder.dart' show planToIcs;
import '../../state/providers.dart';
import '../../state/reminder_sync.dart';
import '../onboarding/labels.dart';
import 'exercise_tile.dart';
import 'week_tools.dart';

class PlanTab extends ConsumerWidget {
  const PlanTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider);
    if (plan == null) return const SizedBox.shrink();
    final todayWd = DateTime.now().weekday;
    final active = ref.watch(activeProgramProvider);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.event_outlined),
              label: const Text('Add to my calendar'),
              onPressed: () {
                final m = reminderMinutesFor(ref) + 30;
                final ics = planToIcs(plan, from: DateTime.now(), hour: (m ~/ 60) % 24, minute: m % 60);
                SharePlus.instance.share(
                  ShareParams(
                    text: 'Open this file with your calendar app to add your workout days for the next 8 weeks.',
                    files: [
                      XFile.fromData(
                        Uint8List.fromList(utf8.encode(ics)),
                        name: 'workouts.ics',
                        mimeType: 'text/calendar',
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        Card(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: ListTile(
            leading: const Icon(Icons.view_list_outlined),
            title: Text(active == null ? 'Ready-made programs' : active.$1.title),
            subtitle: Text(
              active == null
                  ? 'Follow a program instead of the automatic plan.'
                  : 'Week ${active.$2} of ${active.$1.weeks}. Tap to change.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/programs'),
          ),
        ),
        const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 4), child: WeekToolsRow()),
        for (final note in plan.notes)
          ListTile(leading: const Icon(Icons.info_outline), title: Text(note), dense: true),
        const Divider(),
        for (final day in plan.days)
          ExpansionTile(
            initiallyExpanded: day.weekday == todayWd,
            title: Text(weekdayNames[day.weekday - 1]),
            subtitle: Text('${day.title} · ${day.all.length} exercises'),
            children: dayContent(day),
          ),
      ],
    );
  }
}
