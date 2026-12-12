import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/models.dart' show Sex;
import '../../domain/guidelines.dart' show moveBreaksPerDay, moveBreaksToday;
import '../../domain/recovery_rules.dart';
import '../../state/providers.dart';

/// Opens the phone's dialler with the local emergency number filled in. The person presses call.
Future<void> dialEmergency(WidgetRef ref) =>
    launchUrl(Uri(scheme: 'tel', path: emergencyNumberFor(ref.read(regionCodeProvider))));

/// Red "Call emergency" button.
class EmergencyCallButton extends ConsumerWidget {
  const EmergencyCallButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final number = emergencyNumberFor(ref.watch(regionCodeProvider));
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
        icon: const Icon(Icons.call),
        label: Text('Call emergency ($number)'),
        onPressed: () => dialEmergency(ref),
      ),
    );
  }
}

/// Heat illness: signs, what to do, and a 30-minute recheck time (NHS).
Future<void> showHeatHelp(BuildContext context) {
  final back = TimeOfDay.fromDateTime(DateTime.now().add(const Duration(minutes: 30)));
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final t = Theme.of(ctx).textTheme;
      final scheme = Theme.of(ctx).colorScheme;
      Widget dots(List<String> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('•  $s', style: t.bodyLarge),
            ),
        ],
      );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Text('Too hot? Stop and cool down', style: t.headlineSmall),
              Text('Signs of heat exhaustion:', style: t.titleMedium),
              dots(heatExhaustionSigns),
              Text('Do this now:', style: t.titleMedium),
              dots(heatCoolDownSteps),
              Card(
                color: scheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'You should feel better within 30 minutes, by ${back.format(ctx)}. '
                    'Call the emergency number if not, or straight away for any of these:\n'
                    '${heatstrokeSigns.map((s) => '•  $s').join('\n')}\n\n'
                    'Children and older people get ill from heat faster. Stay with them.',
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              ),
              const EmergencyCallButton(),
            ],
          ),
        ),
      );
    },
  );
}

/// Emergency info card: who to call and what a helper should know. Readable without the PIN when the
/// person chooses.
typedef EmergencyInfo = ({String contact, String phone, String health, String medicines, bool onLock});

EmergencyInfo readEmergencyInfo(WidgetRef ref, String profileId) {
  final raw = ref.read(storageProvider).read<Map<dynamic, dynamic>>('emergencyInfo:$profileId') ?? const {};
  return (
    contact: '${raw['contact'] ?? ''}',
    phone: '${raw['phone'] ?? ''}',
    health: '${raw['health'] ?? ''}',
    medicines: '${raw['medicines'] ?? ''}',
    onLock: raw['onLock'] == true,
  );
}

bool hasEmergencyInfo(EmergencyInfo i) =>
    i.contact.isNotEmpty || i.phone.isNotEmpty || i.health.isNotEmpty || i.medicines.isNotEmpty;

Future<void> showEmergencyInfo(BuildContext context, String name, EmergencyInfo i) => showDialog<void>(
  context: context,
  builder: (ctx) => AlertDialog(
    icon: const Icon(Icons.medical_information_outlined),
    title: Text('Emergency info: $name'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (i.contact.isNotEmpty || i.phone.isNotEmpty) Text('Contact: ${i.contact} ${i.phone}'.trim()),
          if (i.health.isNotEmpty) Text('Health: ${i.health}'),
          if (i.medicines.isNotEmpty) Text('Medicines and allergies: ${i.medicines}'),
          if (!hasEmergencyInfo(i)) const Text('Nothing added yet.'),
        ],
      ),
    ),
    actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
  ),
);

/// Settings screen to fill in the emergency info card.
class EmergencyInfoScreen extends ConsumerStatefulWidget {
  const EmergencyInfoScreen({super.key});

  @override
  ConsumerState<EmergencyInfoScreen> createState() => _EmergencyInfoScreenState();
}

class _EmergencyInfoScreenState extends ConsumerState<EmergencyInfoScreen> {
  late final String _id = ref.read(activeProfileProvider)!.id;
  late final EmergencyInfo _start = readEmergencyInfo(ref, _id);
  late final _contact = TextEditingController(text: _start.contact);
  late final _phone = TextEditingController(text: _start.phone);
  late final _health = TextEditingController(text: _start.health);
  late final _meds = TextEditingController(text: _start.medicines);
  late bool _onLock = _start.onLock;

  Future<void> _save() async {
    await ref.read(storageProvider).write('emergencyInfo:$_id', {
      'contact': _contact.text.trim(),
      'phone': _phone.text.trim(),
      'health': _health.text.trim(),
      'medicines': _meds.text.trim(),
      'onLock': _onLock,
    });
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Emergency info')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('What a helper or paramedic should know if you\'re unwell while exercising. All optional.'),
        const SizedBox(height: 12),
        TextField(
          controller: _contact,
          decoration: const InputDecoration(labelText: 'Who to call (name)'),
        ),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Their phone number'),
        ),
        TextField(
          controller: _health,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Health conditions (for example asthma, diabetes)'),
        ),
        TextField(
          controller: _meds,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Medicines and allergies'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Show on the PIN screen'),
          subtitle: const Text('Anyone holding the phone can then read this card without your PIN.'),
          value: _onLock,
          onChanged: (v) => setState(() => _onLock = v),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    ),
  );
}

/// Today card: "I'm ill" and the steps back after a fever.
class IllnessCard extends ConsumerWidget {
  const IllnessCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(illnessProvider);
    final n = ref.read(illnessProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    if (r == null) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.sick_outlined),
          label: const Text('I\'m ill (cold, flu or fever)'),
          onPressed: () => n.set(IllnessRecord(start: DateTime.now())),
        ),
      );
    }
    final now = DateTime.now();
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(Icons.sick_outlined, color: scheme.onSecondaryContainer),
                Text('Getting better', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            Text(illnessMessage(r, now)),
            Wrap(
              spacing: 8,
              children: [
                if (r.feverGone == null)
                  FilledButton.tonal(
                    onPressed: () => n.set(IllnessRecord(start: r.start, feverGone: DateTime.now())),
                    child: const Text('My fever has gone'),
                  ),
                if (r.feverGone != null)
                  TextButton(
                    onPressed: () => n.set(IllnessRecord(start: r.start)),
                    child: const Text('Fever came back'),
                  ),
                TextButton(onPressed: () => n.set(null), child: const Text('I wasn\'t ill')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Pacing: asks the day after a session whether the person crashed.
class CrashCheckCard extends ConsumerWidget {
  const CrashCheckCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pacing = ref.watch(pacingProvider);
    if (!pacing.on) return const SizedBox.shrink();
    final logs = ref.watch(workoutLogProvider);
    final last = logs.isEmpty ? null : logs.map((l) => l.date).reduce((a, b) => a.isAfter(b) ? a : b);
    if (!shouldAskAboutCrash(last, pacing.lastAsked, DateTime.now())) return const SizedBox.shrink();
    final n = ref.read(pacingProvider.notifier);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text('How are you after your last session?', style: Theme.of(context).textTheme.titleMedium),
            const Text('Much more tired, achy, foggy or unwell than usual counts as a crash.'),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(onPressed: () => n.answer(crashed: false), child: const Text('I\'m OK')),
                OutlinedButton(onPressed: () => n.answer(crashed: true), child: const Text('I crashed')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Before a session, for people with diabetes: the blood sugar check. Returns false to skip today.
Future<bool> showDiabetesCheck(BuildContext context) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final t = Theme.of(ctx).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text('Blood sugar check', style: t.headlineSmall),
                for (final s in diabetesPreExerciseTips) Text('•  $s', style: t.bodyLarge),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('My sugar is in range, start'),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not today')),
                ),
              ],
            ),
          ),
        );
      },
    ) ??
    false;

/// Today card: the 4-weekly energy and over-training check.
class EnergyCheckCard extends ConsumerStatefulWidget {
  const EnergyCheckCard({super.key});

  @override
  ConsumerState<EnergyCheckCard> createState() => _EnergyCheckCardState();
}

class _EnergyCheckCardState extends ConsumerState<EnergyCheckCard> {
  bool _answered = false;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(activeProfileProvider);
    if (p == null || _answered) return const SizedBox.shrink();
    final key = 'energyCheck:${p.id}';
    final storage = ref.watch(storageProvider);
    final last = DateTime.tryParse(storage.read<String>(key) ?? '');
    final due = energyCheckDue(
      age: p.age,
      sessions: [for (final l in ref.watch(workoutLogProvider)) l.date],
      lastDone: last,
      now: DateTime.now(),
    );
    if (!due) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.battery_alert_outlined),
        title: const Text('Quick energy check'),
        subtitle: const Text('You\'ve trained a lot this month. Four short questions, once a month.'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final questions = [...energyCheckQuestions, if (p.sex == Sex.female) energyCheckPeriodQuestion];
          final yes = <int>{};
          final done = await showDialog<bool>(
            context: context,
            builder: (ctx) => StatefulBuilder(
              builder: (ctx, set) => AlertDialog(
                title: const Text('Energy check'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, q) in questions.indexed)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(q),
                          value: yes.contains(i),
                          onChanged: (v) => set(() => v == true ? yes.add(i) : yes.remove(i)),
                        ),
                    ],
                  ),
                ),
                actions: [FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Done'))],
              ),
            ),
          );
          if (done != true) return;
          await storage.write(key, DateTime.now().toIso8601String());
          setState(() => _answered = true);
          if (yes.isNotEmpty) {
            await ref.read(profilesProvider.notifier).upsert(p.copyWith(pauseDeficit: true));
            if (mounted) {
              await showDialog<void>(
                context: this.context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Look after your energy'),
                  content: const Text(energyCheckAdvice),
                  actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
                ),
              );
            }
          }
        },
      ),
    );
  }
}

/// Today: log a break from sitting (WHO: sit less, move more, at every age).
class MoveBreakButton extends ConsumerWidget {
  const MoveBreakButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = moveBreaksToday(ref.watch(moveBreaksProvider));
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        icon: const Icon(Icons.directions_walk),
        label: Text('I stood up and moved ($today of $moveBreaksPerDay today)'),
        onPressed: () => ref.read(moveBreaksProvider.notifier).add(),
      ),
    );
  }
}

/// Today: slow breathing and wind-down, for hard days and bedtime.
class BreatheRow extends StatelessWidget {
  const BreatheRow({super.key});

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: OutlinedButton.icon(
          icon: const Icon(Icons.air),
          label: const Text('Breathe 2 min'),
          onPressed: () => GoRouter.of(context).push('/breathe'),
        ),
      ),
      Expanded(
        child: OutlinedButton.icon(
          icon: const Icon(Icons.bedtime_outlined),
          label: const Text('Wind down'),
          onPressed: () => GoRouter.of(context).push('/breathe?wind=1'),
        ),
      ),
    ],
  );
}
