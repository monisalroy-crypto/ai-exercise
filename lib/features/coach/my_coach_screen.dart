import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/notifications.dart';
import '../../core/sealed_file.dart';
import '../../state/reminder_sync.dart';
import '../../domain/coach.dart';
import '../../domain/exercise_library.dart';
import '../../domain/plan_builder.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';
import '../food/barcode_screen.dart';
import 'coach_screen.dart' show askText, weekdayNames;
import 'coach_share.dart';

/// Client side: get a plan from a coach or physio, follow it, and send progress back.
class MyCoachScreen extends ConsumerWidget {
  const MyCoachScreen({super.key});

  Future<void> _import(BuildContext context, WidgetRef ref, String? text) async {
    if (text == null) return;
    final sealed = findSealed(text);
    if (sealed != null) {
      final pw = await askText(context, 'Password for this plan', '');
      if (pw == null || pw.isEmpty || !context.mounted) return;
      final opened = await openSealed(sealed, pw);
      if (!context.mounted) return;
      if (opened == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wrong password, or the plan was changed. Check with your coach.')),
        );
        return;
      }
      text = opened;
    }
    if (needsNewerApp(text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This plan was made by a newer version of AI Exercise. Update the app first.')),
      );
      return;
    }
    final plan = planFromText(text);
    if (plan == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No plan found. Ask your coach to send it again.')));
      return;
    }
    if (plan.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That plan has no exercises.')));
      return;
    }
    var ok = await previewPlan(context, ref, plan);
    if (ok == true && (ref.read(activeProfileProvider)?.age ?? 18) < 18 && context.mounted) {
      ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ask a parent or guardian'),
          content: const Text(
            'A parent or guardian needs to agree before you follow a plan from a coach. '
            'Show them this screen.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('A parent agrees')),
          ],
        ),
      );
    }
    if (ok == true) {
      await ref.read(coachPlanProvider.notifier).set(plan);
      final pid = ref.read(activeProfileProvider)?.id;
      final storage = ref.read(storageProvider);
      await storage.write('coachPlanSince:$pid', DateTime.now().toIso8601String());
      await storage.write('coachFeedback:$pid', <String, String>{});
      await storage.write('coachCheckIn:$pid', <String, String>{});
      // A fixed daily reminder helps people keep up home exercise (whiplash trial, 2024).
      if (!ref.read(settingsProvider).remindersOn && context.mounted) {
        final remind = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Remind you each day?'),
            content: const Text('People who get one daily reminder keep up their home exercises much better.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No thanks')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, remind me')),
            ],
          ),
        );
        if (remind == true && await Reminders.instance.requestPermission()) {
          final s = ref.read(settingsProvider);
          await ref.read(settingsProvider.notifier).update(s.copyWith(remindersOn: true));
          await syncReminder(ref);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(coachPlanProvider);
    final t = Theme.of(context).textTheme;
    final who = plan == null || plan.coachName.isEmpty
        ? 'your ${plan?.family == true ? 'helper' : 'coach'}'
        : plan.coachName;
    return Scaffold(
      appBar: AppBar(title: const Text('My coach or physio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (plan == null)
            const Text(
              'If a gym coach or physio uses AI Exercise, they can send you a weekly plan. It shows up on the days '
              'they chose, and you can send them your progress: every set, rep and weight. Nothing goes through a '
              'server.',
            )
          else ...[
            Text('Plan from $who', style: t.titleLarge),
            Text('Made ${DateFormat.yMMMd().format(plan.created)}'),
            if (DateTime.now().difference(plan.created) > planStaleAfter)
              Text(
                'This plan is over 12 weeks old. Ask $who if it needs an update.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if ((ref.watch(activeProfileProvider)?.age ?? 18) < 18)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Chip(
                  avatar: const Icon(Icons.visibility_outlined, size: 18),
                  label: Text('$who sees only the progress you send'),
                ),
              ),
            if (plan.note.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text('Note: ${plan.note}')),
            const SizedBox(height: 8),
            ..._planDays(plan),
            _FeedbackSection(plan: plan),
            if (plan.questions.isNotEmpty) _CheckInSection(plan: plan),
            const SizedBox(height: 12),
            if (plan.family) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.favorite_outline),
                  label: Text('Send my week to $who'),
                  onPressed: () => _sendWeek(context, ref, plan),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'A short message: workouts and minutes this week, plus anything that hurt. You see it before it goes.',
                style: t.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: (plan.family ? OutlinedButton.icon : FilledButton.icon)(
                icon: const Icon(Icons.send),
                label: Text(plan.family ? 'Send the full details file' : 'Send my progress to $who'),
                onPressed: () => _sendProgress(context, ref, plan),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sends a file with your sessions since you got this plan. You see what\'s in it first, can leave out '
              'weights, form scores or pain check-ins, and can add a password. No food, photos or other health details.',
              style: t.bodySmall,
            ),
            TextButton(onPressed: () => context.push('/reports'), child: const Text('Or make a PDF report instead')),
            const Divider(height: 32),
            Text('Got a new plan?', style: t.titleMedium),
          ],
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR code'),
            onPressed: () async {
              final code = await Navigator.of(context)
                  .push<String>(MaterialPageRoute(builder: (_) => const BarcodeScanScreen(qr: true)));
              if (context.mounted) await _import(context, ref, code);
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.content_paste),
            label: const Text('Paste a code from a message'),
            onPressed: () async {
              final d = await Clipboard.getData(Clipboard.kTextPlain);
              if (!context.mounted) return;
              if (d?.text == null || d!.text!.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copy the whole message from your coach first, then tap this.')),
                );
                return;
              }
              await _import(context, ref, d.text);
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Open a plan file'),
            onPressed: () async {
              final f = await FilePicker.pickFile();
              if (f == null || !context.mounted) return;
              final text = await f.xFile.readAsString();
              if (context.mounted) await _import(context, ref, text);
            },
          ),
          if (plan != null) ...[
            const SizedBox(height: 24),
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Remove your coach\'s plan?'),
                    content: const Text(
                      'The plan is deleted from this phone and your days go back to the app\'s own plan. '
                      'Your history stays. Your coach only ever had what you sent them.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Stop')),
                    ],
                  ),
                );
                if (ok == true) await ref.read(coachPlanProvider.notifier).set(null);
              },
              child: const Text('Remove my coach and this plan'),
            ),
          ],
        ],
      ),
    );
  }

  ProgressReport _report(WidgetRef ref, CoachPlan plan) {
    final pid = ref.read(activeProfileProvider)?.id;
    final since =
        DateTime.tryParse(ref.read(storageProvider).read<String>('coachPlanSince:$pid') ?? '') ?? plan.created;
    return buildProgressReport(
      plan,
      clientName: ref.read(activeProfileProvider)?.name ?? '',
      logs: ref.read(workoutLogProvider),
      pain: ref.read(painProvider),
      since: since,
      feedback: {
        for (final e in (ref.read(storageProvider).read<Map<dynamic, dynamic>>('coachFeedback:$pid') ?? {}).entries)
          '${e.key}': ?ExerciseFeedback.values.where((f) => f.name == '${e.value}').firstOrNull,
      },
      checkIn: [
        for (final q in plan.questions)
          if ((ref.read(storageProvider).read<Map<dynamic, dynamic>>('coachCheckIn:$pid') ?? {})[q] case final String a
              when a.trim().isNotEmpty)
            (q, a.trim()),
      ],
    );
  }

  /// Caregiver mode: share a plain weekly message the family helper can read in any chat app.
  Future<void> _sendWeek(BuildContext context, WidgetRef ref, CoachPlan plan) async {
    final text = weeklyCardText(_report(ref, plan), sessionsAsked: plan.sessionsPerWeek, now: DateTime.now());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your week'),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok == true) await SharePlus.instance.share(ShareParams(text: text));
  }

  Future<void> _sendProgress(BuildContext context, WidgetRef ref, CoachPlan plan) async {
    final report = _report(ref, plan);
    if (report.sessions.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No sessions since you got this plan yet. Do a workout first.')));
      return;
    }
    if ((ref.read(activeProfileProvider)?.age ?? 18) < 18) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Show a parent first'),
          content: const Text('A parent or guardian should see what you\'re sending before it goes.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('A parent has seen it')),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    if (context.mounted) await sendProgressWithChoices(context, report, plan.coachName);
  }
}

/// The client's sessions and pain check-ins since [since], for the coach.
ProgressReport buildProgressReport(
  CoachPlan plan, {
  required String clientName,
  required List<WorkoutLog> logs,
  required List<PainCheck> pain,
  required DateTime since,
  Map<String, ExerciseFeedback> feedback = const {},
  List<(String, String)> checkIn = const [],
}) => ProgressReport(
  feedback: feedback,
  checkIn: checkIn,
  planId: plan.id,
  clientName: clientName,
  made: DateTime.now(),
  sessions: [
    for (final l in logs)
      if (!l.date.isBefore(since)) l,
  ]..sort((a, b) => a.date.compareTo(b.date)),
  pain: [
    for (final p in pain)
      if (!p.date.isBefore(since)) (p.date, p.level, p.kind.name),
  ],
);

List<Widget> _planDays(CoachPlan plan) => [
  for (var d = 1; d <= 7; d++)
    if (plan.days[d] case final list? when list.isNotEmpty)
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(weekdayNames[d - 1]),
        subtitle: Text(
          [
            for (final x in list)
              '${exercisesById[x.exerciseId]?.name ?? x.exerciseId}: ${x.sets} × '
                  '${x.reps != null ? '${x.reps}' : '${x.seconds}s'}${x.note.isEmpty ? '' : ' (${x.note})'}',
          ].join('\n'),
        ),
      ),
];

/// Shows what's in a plan before using it, with a warning for any exercise the app would normally avoid for
/// this person. Returns true to use it.
Future<bool?> previewPlan(BuildContext context, WidgetRef ref, CoachPlan plan) {
  final p = ref.read(activeProfileProvider);
  final suits = p == null ? (Exercise _) => true : suitsPerson(p);
  final prescribedOk = p == null ? (Exercise _) => true : suitsPrescribed(p);
  final all = {
    for (final list in plan.days.values)
      for (final x in list) ?exercisesById[x.exerciseId],
  };
  final leftOut = {
    for (final e in all)
      if (!prescribedOk(e)) e.name,
  };
  final flagged = {
    for (final e in all)
      if (prescribedOk(e) && !suits(e)) e.name,
  };
  final who = plan.coachName.isEmpty ? 'your coach' : plan.coachName;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Plan from $who'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (plan.clientName.isNotEmpty) Text('For ${plan.clientName}'),
            ..._planDays(plan),
            if (leftOut.isNotEmpty)
              Text(
                'Left out for safety: ${leftOut.join(', ')}. These don\'t suit your health answers, age, '
                'equipment or settings, or you paused them after pain. Ask $who for a different move.',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            if (flagged.isNotEmpty)
              Text(
                'Check with $who: the app would normally avoid ${flagged.join(', ')} for you, because of '
                'pain in that area or the difficulty level. They are kept because $who chose them.',
              ),
            const Text('These days replace the app\'s plan. Warm-ups, cool-downs and safety checks stay.'),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use this plan')),
      ],
    ),
  );
}

/// Client: tell the coach how each exercise felt.
class _FeedbackSection extends ConsumerStatefulWidget {
  const _FeedbackSection({required this.plan});
  final CoachPlan plan;

  @override
  ConsumerState<_FeedbackSection> createState() => _FeedbackSectionState();
}

class _FeedbackSectionState extends ConsumerState<_FeedbackSection> {
  String get _key => 'coachFeedback:${ref.read(activeProfileProvider)?.id}';

  @override
  Widget build(BuildContext context) {
    final saved = Map<String, String>.from(
      (ref.watch(storageProvider).read<Map<dynamic, dynamic>>(_key) ?? {}).map((k, v) => MapEntry('$k', '$v')),
    );
    final ids = {
      for (final list in widget.plan.days.values)
        for (final x in list) x.exerciseId,
    };
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Tell your coach how each exercise feels'),
      subtitle: Text('${saved.length} of ${ids.length} rated. Sent with your progress.'),
      children: [
        for (final id in ids)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exercisesById[id]?.name ?? id, style: Theme.of(context).textTheme.titleSmall),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in ExerciseFeedback.values)
                      ChoiceChip(
                        label: Text(exerciseFeedbackLabel(f)),
                        selected: saved[id] == f.name,
                        onSelected: (v) async {
                          final next = {...saved};
                          v ? next[id] = f.name : next.remove(id);
                          await ref.read(storageProvider).write(_key, next);
                          setState(() {});
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Client: answer the coach's check-in questions.
class _CheckInSection extends ConsumerWidget {
  const _CheckInSection({required this.plan});
  final CoachPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = 'coachCheckIn:${ref.read(activeProfileProvider)?.id}';
    final saved = ref.watch(storageProvider).read<Map<dynamic, dynamic>>(key) ?? {};
    final answered = plan.questions.where((q) => '${saved[q] ?? ''}'.trim().isNotEmpty).length;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.question_answer_outlined),
      title: const Text('Check-in questions'),
      subtitle: Text('$answered of ${plan.questions.length} answered. Sent with your progress.'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final controllers = [for (final q in plan.questions) TextEditingController(text: '${saved[q] ?? ''}')];
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Check-in'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final (i, q) in plan.questions.indexed)
                    TextField(
                      controller: controllers[i],
                      maxLines: null,
                      decoration: InputDecoration(labelText: q),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
            ],
          ),
        );
        if (ok != true) return;
        await ref.read(storageProvider).write(key, {
          for (final (i, q) in plan.questions.indexed) q: controllers[i].text.trim(),
        });
        (context as Element).markNeedsBuild();
      },
    );
  }
}
