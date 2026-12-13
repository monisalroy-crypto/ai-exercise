import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/health_service.dart';
import '../../domain/guidelines.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

/// Sleep, weight, water and heart rate from Health Connect (where the Pixel Watch syncs), read on the phone.
class WatchDataScreen extends ConsumerStatefulWidget {
  const WatchDataScreen({super.key});

  @override
  ConsumerState<WatchDataScreen> createState() => _WatchDataScreenState();
}

class _WatchDataScreenState extends ConsumerState<WatchDataScreen> {
  bool _loading = false;

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await ref.read(healthProvider.notifier).refresh();
    if (mounted) setState(() => _loading = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(activeProfileProvider);
    final allowed = healthConnectAllowed(p, ref.watch(settingsProvider).healthProfileId);
    final h = ref.watch(healthProvider);
    final text = Theme.of(context).textTheme;
    final logs = ref.watch(workoutLogProvider);
    final weights = ref.watch(weightLogProvider);
    final lastWeight = weights.isEmpty ? null : (weights.toList()..sort((a, b) => a.date.compareTo(b.date))).last;
    final newerWeight =
        h.weightKg != null && h.weightDate != null && (lastWeight == null || h.weightDate!.isAfter(lastWeight.date));
    final recent = [
      for (final l in (logs.toList()..sort((a, b) => b.date.compareTo(a.date))).take(10))
        if (l.minutes > 0)
          if (heartRateDuring(h.heartRates, l.date, l.date.add(Duration(minutes: l.minutes))) case final hr?) (l, hr),
    ];
    String hm(int m) => '${m ~/ 60} h ${m % 60} min';
    return Scaffold(
      appBar: AppBar(
        title: const Text('From your watch'),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _loading ? null : _refresh),
        ],
      ),
      body: !allowed || p == null
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Turn on "Use my watch data" in Settings first. It is for the phone owner, 18 and over.',
                style: text.bodyLarge,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Read from Health Connect, where your Pixel Watch syncs through the Google Health app. The watch '
                  'syncs every so often, so the newest numbers can take a while to appear. Nothing leaves the phone.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.bedtime_outlined),
                    title: Text(
                      h.sleepMinutes == null ? 'Sleep: no data yet' : 'Sleep last night: ${hm(h.sleepMinutes!)}',
                    ),
                    subtitle: Text(
                      'Aim for ${sleepTargetText(p.age)}. Today\'s check-in uses this if you don\'t pick.',
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.monitor_weight_outlined),
                    title: Text(
                      h.weightKg == null
                          ? 'Weight: no scale data'
                          : 'Weight: ${h.weightKg!.toStringAsFixed(1)} kg (${DateFormat.MMMd().format(h.weightDate!)})',
                    ),
                    subtitle: Text(newerWeight ? 'Newer than your weight log' : 'From a smart scale or another app'),
                    trailing: newerWeight && !p.noNumbers
                        ? TextButton(
                            onPressed: () async {
                              final kg = h.weightKg!;
                              await ref
                                  .read(weightLogProvider.notifier)
                                  .add(WeightEntry(id: uuid.v4(), date: h.weightDate!, kg: kg));
                              await ref
                                  .read(profilesProvider.notifier)
                                  .upsert(p.copyWith(weightKg: (kg * 10).round() / 10));
                            },
                            child: const Text('Add to my log'),
                          )
                        : null,
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.water_drop_outlined),
                    title: Text(
                      h.waterLitresToday == null
                          ? 'Water: none logged in other apps today'
                          : 'Water today: ${h.waterLitresToday!.toStringAsFixed(1)} litres (other apps)',
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.favorite_border),
                    title: Text(
                      h.restingHeartRate == null
                          ? 'Resting heart rate: no data'
                          : 'Resting heart rate: ${h.restingHeartRate}',
                    ),
                    subtitle: Text('${h.heartRates.length} heart rate readings in the last 3 days'),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Heart rate in your app sessions', style: text.titleMedium),
                if (recent.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('No sessions in the last 3 days with watch heart rate yet.'),
                  )
                else
                  for (final (l, (avg, peak)) in recent)
                    ListTile(
                      title: Text(DateFormat('EEE d MMM, HH:mm').format(l.date)),
                      subtitle: Text('${l.minutes} min'),
                      trailing: Text('avg $avg · peak $peak', style: text.titleSmall),
                    ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.lock_open_outlined),
                  label: const Text('Allow sleep, weight, water and heart rate'),
                  onPressed: () async {
                    await HealthService.instance.connect();
                    await _refresh();
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Only for your own trend. Heart numbers from a watch are estimates; on a beta blocker, go by how '
                  'hard it feels.',
                  style: text.bodySmall,
                ),
              ],
            ),
    );
  }
}
