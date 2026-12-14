import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/barcode_lookup.dart';
import '../../core/online_food.dart';
import '../../domain/food_library.dart';
import '../../domain/micros.dart';
import '../../domain/models.dart';
import '../../domain/nutrition.dart';
import '../../domain/saved_lookups.dart';
import '../../state/providers.dart';
import 'barcode_screen.dart';
import 'food_photo_screen.dart';
import 'label_scan_screen.dart';
import 'voice_food_screen.dart';
import '../../domain/allergens.dart';

String _meal(DateTime now) => now.hour < 11
    ? 'Breakfast'
    : now.hour < 16
    ? 'Lunch'
    : now.hour < 22
    ? 'Dinner'
    : 'Snack';

/// Search the built-in food list (Indian dishes plus ~6,000 everyday foods). Returns true if the person chose to
/// type a food in themselves instead.
Future<bool> pickLibraryFood(BuildContext context, WidgetRef ref) async {
  final typeOwn = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const _PickerSheet(),
  );
  return typeOwn == true;
}

class _PickerSheet extends ConsumerStatefulWidget {
  const _PickerSheet();

  @override
  ConsumerState<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends ConsumerState<_PickerSheet> {
  String _q = '';
  final _search = TextEditingController();
  String? _photoNote;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    final picked = await Navigator.of(context).push<Object>(MaterialPageRoute(builder: (_) => const FoodPhotoScreen()));
    if (picked == null || !mounted) return;
    if (picked is LibraryFood) {
      // An online estimate: go straight to the portion step.
      final saved = await _amountSheet(context, ref, picked);
      if (saved && mounted) Navigator.pop(context, false);
      return;
    }
    final dish = picked as String;
    if (!worldFoodsLoaded) await loadWorldFoods();
    final q = bestQueryFor(dish);
    setState(() {
      _q = q;
      _search.text = q;
      _photoNote = q.isEmpty
          ? '"$dish" isn\'t in the food list. Search for something similar, or type it in yourself.'
          : q.toLowerCase() == dish.toLowerCase()
          ? null
          : 'Photo: "$dish". Showing the closest foods in the list; pick the best match.';
    });
  }

  Future<void> _searchOnline() async {
    final settings = ref.read(settingsProvider);
    final food = await showModalBottomSheet<LibraryFood>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _OnlineResults(query: _q.trim(), usdaKey: settings.usdaKey),
    );
    if (food == null || !mounted) return;
    final saved = await _amountSheet(context, ref, food);
    if (saved && mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    final saved = searchSaved(ref.watch(savedLookupsProvider), _q);
    final results = [
      ...saved,
      for (final f in searchFoods(_q))
        if (!saved.any((s) => s.name == f.name)) f,
    ];
    final full = ref.watch(settingsProvider).fullMacros;
    final avoid = ref.watch(allergiesProvider);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      builder: (ctx, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _search,
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search: roti, pasta, chicken, banana...',
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          if (_photoNote != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(_photoNote!, style: Theme.of(context).textTheme.bodySmall),
            ),
          if (ref.watch(settingsProvider).onlineFoodSearch && _q.trim().length > 1)
            ListTile(
              leading: const Icon(Icons.travel_explore),
              title: Text('Search online for "${_q.trim()}"'),
              subtitle: const Text('USDA FoodData Central. Only your search words are sent'),
              onTap: _searchOnline,
            ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo of your food'),
            subtitle: const Text('The phone guesses the dish (no internet), you check it'),
            onTap: _photo,
          ),
          ListTile(
            leading: const Icon(Icons.mic_none),
            title: const Text('Say what you ate'),
            subtitle: const Text('"Two rotis and a bowl of dal". You check each food before it\'s saved'),
            onTap: () async {
              final meal = _meal(DateTime.now());
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => VoiceFoodScreen(meal: meal, date: foodTimeFor(ref.read(foodDayProvider), meal)),
                ),
              );
              if (saved == true && context.mounted) Navigator.pop(context, false);
            },
          ),
          ListTile(
            leading: const Icon(Icons.document_scanner_outlined),
            title: const Text('Read a nutrition label'),
            subtitle: const Text('Photo of the table on a packet. Read on your phone, you check the numbers'),
            onTap: () async {
              final meal = _meal(DateTime.now());
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => LabelScanScreen(meal: meal, date: foodTimeFor(ref.read(foodDayProvider), meal)),
                ),
              );
              if (saved == true && context.mounted) Navigator.pop(context, false);
            },
          ),
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Scan a barcode'),
            subtitle: const Text('Packaged food: looks it up in Open Food Facts'),
            onTap: () async {
              final result = await _scan(context, ref);
              if (!context.mounted) return;
              if (result == _ScanOutcome.saved) Navigator.pop(context, false);
              if (result == _ScanOutcome.typeOwn) Navigator.pop(context, true);
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Type it in myself'),
            subtitle: const Text('For packaged food, use the numbers on the label'),
            onTap: () => Navigator.pop(context, true),
          ),
          const Divider(height: 1),
          Expanded(
            child: results.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Not in the list. Tap "Type it in myself" above.'),
                  )
                : ListView.builder(
                    controller: scroll,
                    itemCount: results.length,
                    itemBuilder: (ctx, i) {
                      final f = results[i];
                      return ListTile(
                        title: Text(f.name),
                        subtitle: Text(
                          [
                            if (saved.contains(f)) 'Looked up before',
                            if (f.altName.isNotEmpty) f.altName,
                            f.serving,
                            if (full) '${f.proteinG.round()} g protein',
                            if (clashes(f.name, avoid, tags: f.labelAllergens) case final c when c.isNotEmpty)
                              'May contain ${c.map(allergenLabel).join(', ').toLowerCase()}',
                          ].join(' · '),
                        ),
                        trailing: Text('${f.kcal} kcal'),
                        onTap: () async {
                          final saved = await _amountSheet(context, ref, f);
                          if (saved && context.mounted) Navigator.pop(context, false);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

Future<bool> _amountSheet(BuildContext context, WidgetRef ref, LibraryFood f, {String? barcode}) async {
  final perGram = f.serving == '100 g';
  final amounts = perGram ? const [0.25, 0.5, 1.0, 1.5, 2.0, 3.0] : const [0.5, 1.0, 1.5, 2.0, 3.0];
  var times = 1.0;
  var meal = _meal(DateTime.now());
  CookingFat? fat;
  var fatTsp = 1.0;
  String label(double t) => perGram
      ? '${(t * 100).round()} g'
      : t == 0.5
      ? '½'
      : t == 1.5
      ? '1½'
      : t.toStringAsFixed(0);
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text(f.name, style: Theme.of(ctx).textTheme.titleLarge),
              if (clashes(f.name, ref.read(allergiesProvider), tags: f.labelAllergens) case final c when c.isNotEmpty)
                Card(
                  color: Theme.of(ctx).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      spacing: 8,
                      children: [
                        const Icon(Icons.warning_amber_rounded),
                        Expanded(
                          child: Text(
                            'May contain ${c.map(allergenLabel).join(', ').toLowerCase()}, which you avoid. '
                            'Check the label or recipe.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Text(perGram ? 'How much? Values are per 100 g.' : 'How much? One serving is ${f.serving}.'),
              if (f.source == FoodSource.usdaOnline && f.altName.isNotEmpty) Text('Typical portion: ${f.altName}.'),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in amounts)
                    ChoiceChip(
                      label: Text(label(t)),
                      selected: times == t,
                      onSelected: (_) => setState(() => times = t),
                    ),
                ],
              ),
              Text(
                '${(f.kcal * times).round()} kcal · ${(f.proteinG * times).round()} g protein',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              Text('Cooked with extra oil, ghee or butter?', style: Theme.of(ctx).textTheme.titleSmall),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('No'),
                    selected: fat == null,
                    onSelected: (_) => setState(() => fat = null),
                  ),
                  for (final c in CookingFat.values)
                    ChoiceChip(
                      label: Text(cookingFatLabel(c)),
                      selected: fat == c,
                      onSelected: (_) => setState(() => fat = c),
                    ),
                ],
              ),
              if (fat case final c?) ...[
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (t, l) in const [(1.0, '1 tsp'), (2.0, '2 tsp'), (3.0, '1 tbsp')])
                      ChoiceChip(label: Text(l), selected: fatTsp == t, onSelected: (_) => setState(() => fatTsp = t)),
                  ],
                ),
                Text(
                  '${cookingFatLabel(c)} adds about ${cookingFatFor(c, fatTsp).kcal} kcal. Saved as its own line.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Breakfast', label: Text('Breakfast')),
                  ButtonSegment(value: 'Lunch', label: Text('Lunch')),
                  ButtonSegment(value: 'Dinner', label: Text('Dinner')),
                  ButtonSegment(value: 'Snack', label: Text('Snack')),
                ],
                selected: {meal},
                onSelectionChanged: (s) => setState(() => meal = s.first),
              ),
              Text(
                'Estimate from: ${sourceLabel(f.source)}. Home recipes and portions vary.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok != true) return false;
  double r(double v) => (v * times * 10).round() / 10;
  await ref
      .read(foodProvider.notifier)
      .add(
        FoodEntry(
          id: uuid.v4(),
          date: foodTimeFor(ref.read(foodDayProvider), meal),
          name: perGram ? '${f.name}, ${label(times)}' : (times == 1 ? f.name : '${f.name} × ${label(times)}'),
          calories: (f.kcal * times).round(),
          proteinG: r(f.proteinG),
          carbsG: r(f.carbsG),
          fatG: r(f.fatG),
          fibreG: r(f.fibreG ?? 0),
          sugarG: r(f.sugarG ?? 0),
          meal: meal,
          micros: {for (final e in microsPerServing(f).entries) e.key: e.value * times},
        ),
      );
  if (fat case final c?) {
    final x = cookingFatFor(c, fatTsp);
    final amount = fatTsp == 3 ? '1 tbsp' : '${fatTsp.round()} tsp';
    await ref
        .read(foodProvider.notifier)
        .add(
          FoodEntry(
            id: uuid.v4(),
            date: foodTimeFor(ref.read(foodDayProvider), meal),
            name: '${cookingFatLabel(c)} in cooking, $amount',
            calories: x.kcal,
            fatG: x.fatG,
            meal: meal,
            micros: {'satFat': ?x.satFatG},
          ),
        );
  }
  if (f.source == FoodSource.openFoodFacts || f.source == FoodSource.usdaOnline) {
    await ref.read(savedLookupsProvider.notifier).remember(f, barcode: barcode);
  }
  return true;
}

class _OnlineResults extends StatefulWidget {
  const _OnlineResults({required this.query, required this.usdaKey});
  final String query;
  final String usdaKey;

  @override
  State<_OnlineResults> createState() => _OnlineResultsState();
}

class _OnlineResultsState extends State<_OnlineResults> {
  OnlineResult? _result;
  List<LibraryFood> _foods = const [];

  @override
  void initState() {
    super.initState();
    searchUsdaOnline(widget.query, key: widget.usdaKey).then((r) {
      if (mounted) {
        setState(() {
          _result = r.$1;
          _foods = r.$2;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.8,
    builder: (ctx, scroll) => _result == null
        ? const Center(child: CircularProgressIndicator())
        : _result != OnlineResult.found
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _result == OnlineResult.notFound
                  ? 'USDA has nothing for "${widget.query}". Try a simpler word, or type it in yourself.'
                  : onlineProblem(_result!, service: 'USDA'),
            ),
          )
        : ListView(
            controller: scroll,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'From USDA FoodData Central (US foods). Values are per 100 g.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ),
              for (final f in _foods)
                ListTile(
                  title: Text(f.name),
                  subtitle: Text(
                    [if (f.altName.isNotEmpty) f.altName, '${f.proteinG.round()} g protein per 100 g'].join(' · '),
                  ),
                  trailing: Text('${f.kcal} kcal'),
                  onTap: () => Navigator.pop(ctx, f),
                ),
            ],
          ),
  );
}

enum _ScanOutcome { saved, typeOwn, cancelled }

Future<_ScanOutcome> _scan(BuildContext context, WidgetRef ref) async {
  final code = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const BarcodeScanScreen()));
  if (code == null || !context.mounted) return _ScanOutcome.cancelled;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  // A product scanned and logged before is on the phone already, so it works without internet.
  final known = savedForBarcode(ref.read(savedLookupsProvider), code);
  final (result, food) = known != null ? (LookupResult.found, known) : await lookUpBarcode(code);
  if (!context.mounted) return _ScanOutcome.cancelled;
  Navigator.pop(context); // progress
  if (food != null) {
    return await _amountSheet(context, ref, food, barcode: code) ? _ScanOutcome.saved : _ScanOutcome.cancelled;
  }
  final typeOwn = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(result == LookupResult.offline ? 'Couldn\'t look it up' : 'Not found'),
      content: Text(
        result == LookupResult.offline
            ? 'Barcode lookup needs the internet. You can type the numbers from the label instead.'
            : 'This product isn\'t in Open Food Facts yet. You can type the numbers from the label instead.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Type it in')),
      ],
    ),
  );
  return typeOwn == true ? _ScanOutcome.typeOwn : _ScanOutcome.cancelled;
}
