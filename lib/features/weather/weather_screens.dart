import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/weather_service.dart';
import '../../domain/weather.dart';
import '../../state/extra_providers.dart';
import '../../state/providers.dart';

/// Opt-in weather and air quality tips (Settings).
class WeatherSettingsScreen extends ConsumerStatefulWidget {
  const WeatherSettingsScreen({super.key});

  @override
  ConsumerState<WeatherSettingsScreen> createState() => _WeatherSettingsScreenState();
}

class _WeatherSettingsScreenState extends ConsumerState<WeatherSettingsScreen> {
  final _town = TextEditingController();
  String? _problem;
  bool _busy = false;

  Future<void> _useLocation() async {
    setState(() => _busy = true);
    final (pos, problem) = await WeatherService.roughLocation();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
    if (pos == null) return;
    await ref
        .read(weatherPrefsProvider.notifier)
        .set(WeatherPrefs(on: true, lat: pos.$1, lon: pos.$2, place: 'Near you'));
  }

  Future<void> _findTown() async {
    if (_town.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final r = await WeatherService.findPlace(_town.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = r == null ? 'Couldn\'t find that place, or no internet.' : null;
    });
    if (r == null) return;
    await ref.read(weatherPrefsProvider.notifier).set(WeatherPrefs(on: true, lat: r.$1, lon: r.$2, place: r.$3));
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(weatherPrefsProvider);
    final p = ref.watch(activeProfileProvider);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Weather and air tips')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Shows a tip on Today when it is hot, the sun is strong, the air is poor or (in Europe) pollen is high, '
            'and suggests an indoor session when that is safer. Extra care for children, over-65s and people with '
            '${airSensitiveLabel().toLowerCase()}.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'This uses the internet: your town\'s rough position (rounded to about 10 km) is sent to Open-Meteo, '
            'a free weather service. Nothing else is sent.',
            style: text.bodyMedium,
          ),
          if ((p?.age ?? 0) < weatherMinAge)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text('Weather tips are for ages $weatherMinAge and over.', style: text.titleMedium),
            )
          else ...[
            SwitchListTile(
              title: const Text('Weather and air tips'),
              subtitle: Text(prefs.on && prefs.hasPlace ? 'On for ${prefs.place}' : 'Off'),
              value: prefs.on && prefs.hasPlace,
              onChanged: (v) => v ? _useLocation() : ref.read(weatherPrefsProvider.notifier).set(const WeatherPrefs()),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.my_location),
              label: const Text('Use my rough location'),
              onPressed: _busy ? null : _useLocation,
            ),
            const SizedBox(height: 12),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: TextField(
                    controller: _town,
                    decoration: const InputDecoration(labelText: 'Or type your town'),
                    onSubmitted: (_) => _findTown(),
                  ),
                ),
                OutlinedButton(onPressed: _busy ? null : _findTown, child: const Text('Find')),
              ],
            ),
            if (_problem != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_problem!)),
          ],
          const SizedBox(height: 16),
          Text('Weather data by Open-Meteo.com (CC BY 4.0).', style: text.bodySmall),
        ],
      ),
    );
  }
}

/// Today's weather tips, if switched on and there is something worth saying.
class WeatherCard extends ConsumerWidget {
  const WeatherCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    final p = ref.watch(activeProfileProvider);
    if (w == null || p == null || p.age < weatherMinAge) return const SizedBox.shrink();
    final tips = weatherTips(w, age: p.age, conditionIds: p.conditionIds);
    if (tips.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final serious = tips.any((t) => t.serious);
    final indoors = tips.any((t) => t.indoors);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: serious ? scheme.errorContainer : scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(serious ? Icons.warning_amber_rounded : Icons.wb_sunny_outlined),
                Expanded(
                  child: Text(
                    'Weather today${w.place.isEmpty ? '' : ', ${w.place}'}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            for (final t in tips) Text(t.text),
            if (indoors)
              TextButton.icon(
                icon: const Icon(Icons.home_outlined),
                label: const Text('Indoor cardio ideas'),
                onPressed: () => context.push('/cardio'),
              ),
            Text('Open-Meteo.com', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
