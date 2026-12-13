import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../domain/allergens.dart';
import '../../domain/food_library.dart';
import '../../domain/micros.dart';
import '../../domain/models.dart';
import '../../domain/voice_food.dart';
import '../../state/providers.dart';

/// "Say what you ate": speech is turned into words on the phone, matched to the food list, and the person
/// ticks and fixes each item before it's saved. Typing the sentence works too.
class VoiceFoodScreen extends ConsumerStatefulWidget {
  const VoiceFoodScreen({super.key, required this.meal, required this.date});
  final String meal;
  final DateTime date;

  @override
  ConsumerState<VoiceFoodScreen> createState() => _VoiceFoodScreenState();
}

class _Guess {
  _Guess(this.spoken, this.food, this.servings);
  final SpokenFood spoken;
  LibraryFood? food;
  double servings;
  bool keep = true;
}

class _VoiceFoodScreenState extends ConsumerState<VoiceFoodScreen> {
  final _stt = SpeechToText();
  final _text = TextEditingController();
  bool _listening = false;
  String? _problem;
  late String _meal = widget.meal;
  List<_Guess> _guesses = const [];

  @override
  void dispose() {
    _stt.stop();
    _text.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    if (_listening) {
      await _stt.stop();
      setState(() => _listening = false);
      return;
    }
    var ready = false;
    try {
      ready = await _stt.initialize(
        onStatus: (s) {
          if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) {
            if (mounted) setState(() => _listening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _listening = false);
        },
      );
    } catch (_) {}
    if (!ready) {
      setState(
        () => _problem = 'Voice needs microphone permission and Google speech on this phone. You can type instead.',
      );
      return;
    }
    setState(() {
      _listening = true;
      _problem = null;
    });
    await _stt.listen(
      onResult: (r) {
        _text.text = r.recognizedWords;
        if (r.finalResult) _match();
      },
      listenOptions: SpeechListenOptions(onDevice: true, partialResults: true, pauseFor: const Duration(seconds: 3)),
    );
  }

  Future<void> _match() async {
    if (!worldFoodsLoaded) await loadWorldFoods();
    final parsed = parseSpokenFood(_text.text);
    setState(() {
      if (parsed.meal != null) _meal = parsed.meal!;
      _guesses = [
        for (final s in parsed.items)
          (() {
            final f = bestMatch(s.words, (q) => searchFoods(q, limit: 5));
            return _Guess(s, f, f == null ? 1 : servingsFor(s, f));
          })(),
      ];
    });
  }

  Future<void> _save() async {
    final notifier = ref.read(foodProvider.notifier);
    var n = 0;
    for (final g in _guesses) {
      final f = g.food;
      if (!g.keep || f == null) continue;
      final k = g.servings;
      double r(double v) => (v * k * 10).round() / 10;
      await notifier.add(
        FoodEntry(
          id: uuid.v4(),
          date: widget.date,
          name: f.serving == '100 g' ? '${f.name}, ${(100 * k).round()} g' : (k == 1 ? f.name : '${f.name} × $k'),
          calories: (f.kcal * k).round(),
          proteinG: r(f.proteinG),
          carbsG: r(f.carbsG),
          fatG: r(f.fatG),
          fibreG: r(f.fibreG ?? 0),
          sugarG: r(f.sugarG ?? 0),
          meal: _meal,
          micros: {for (final e in microsPerServing(f).entries) e.key: e.value * k},
        ),
      );
      n++;
    }
    if (mounted) Navigator.of(context).pop(n > 0);
  }

  String _amount(_Guess g) {
    final f = g.food!;
    if (f.serving == '100 g') return '${(100 * g.servings).round()} g';
    final s = g.servings == g.servings.roundToDouble() ? g.servings.toStringAsFixed(0) : g.servings.toStringAsFixed(1);
    return '$s × ${f.serving}';
  }

  void _step(_Guess g, int dir) => setState(() {
    final step = g.food!.serving == '100 g' ? 0.25 : 0.5;
    g.servings = (g.servings + dir * step).clamp(step, 20);
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final avoid = ref.watch(allergiesProvider);
    final kept = _guesses.where((g) => g.keep && g.food != null).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Say what you ate')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('For example: "Two rotis, a bowl of dal and a glass of milk for dinner".'),
          const SizedBox(height: 12),
          Center(
            child: FilledButton.tonalIcon(
              icon: Icon(_listening ? Icons.stop_circle_outlined : Icons.mic_none, size: 32),
              label: Text(_listening ? 'Listening... tap to stop' : 'Tap and speak'),
              onPressed: _listen,
            ),
          ),
          if (_problem != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_problem!)),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'What you ate (you can type here too)',
              suffixIcon: IconButton(tooltip: 'Find these foods', icon: const Icon(Icons.search), onPressed: _match),
            ),
            onSubmitted: (_) => _match(),
          ),
          const SizedBox(height: 8),
          Text('Speech is turned into words on your phone. Nothing is sent.', style: text.bodySmall),
          if (_guesses.isNotEmpty) ...[
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Breakfast', label: Text('Breakfast')),
                ButtonSegment(value: 'Lunch', label: Text('Lunch')),
                ButtonSegment(value: 'Dinner', label: Text('Dinner')),
                ButtonSegment(value: 'Snack', label: Text('Snack')),
              ],
              selected: {_meal},
              onSelectionChanged: (s) => setState(() => _meal = s.first),
            ),
            const SizedBox(height: 8),
            Text('Check each one. Amounts are guesses.', style: text.titleMedium),
            for (final g in _guesses)
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                  child: g.food == null
                      ? ListTile(
                          title: Text('"${g.spoken.words}"'),
                          subtitle: const Text('Not found in the food list. Add it from search instead.'),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CheckboxListTile(
                              value: g.keep,
                              onChanged: (v) => setState(() => g.keep = v ?? false),
                              title: Text(g.food!.name),
                              subtitle: Text(
                                [
                                  'You said "${g.spoken.words}"',
                                  '${(g.food!.kcal * g.servings).round()} kcal',
                                  if (clashes(g.food!.name, avoid, tags: g.food!.labelAllergens) case final c
                                      when c.isNotEmpty)
                                    'May contain ${c.map(allergenLabel).join(', ').toLowerCase()}',
                                ].join(' · '),
                              ),
                            ),
                            Row(
                              children: [
                                const SizedBox(width: 16),
                                Expanded(child: Text(_amount(g), style: text.titleMedium)),
                                IconButton.outlined(
                                  tooltip: 'Less',
                                  icon: const Icon(Icons.remove),
                                  onPressed: () => _step(g, -1),
                                ),
                                const SizedBox(width: 8),
                                IconButton.outlined(
                                  tooltip: 'More',
                                  icon: const Icon(Icons.add),
                                  onPressed: () => _step(g, 1),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: kept == 0 ? null : _save,
              child: Text(kept == 0 ? 'Nothing to add' : 'Add $kept ${kept == 1 ? 'food' : 'foods'}'),
            ),
          ],
        ],
      ),
    );
  }
}
