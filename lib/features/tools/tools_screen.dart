import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/calculators.dart';
import '../../domain/models.dart';
import '../../domain/nutrition.dart';
import '../../state/providers.dart';

/// Free calculators. Body-size tools are hidden for under-18s and when the
/// person has chosen to see no numbers about their body.
class ToolsScreen extends ConsumerWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(activeProfileProvider);
    if (p == null) return const SizedBox.shrink();
    final adult = p.age >= 18;
    final bodyTools = adult && !p.noNumbers;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Tools')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Quick estimates from standard formulas. Your body is more than a number.', style: text.bodyMedium),
          if (p.age >= 13) _HeartZonesTool(age: p.age),
          if (adult) _WaterTool(sex: p.sex),
          if (adult) _OneRepMaxTool(),
          if (p.age >= 13) const _PlateTool(),
          if (bodyTools) _CaloriesTool(profile: p),
          if (bodyTools) _BmiTool(profile: p),
          if (bodyTools) _BodyFatTool(profile: p),
          if (adult) const _SupplementsCard(),
          if (p.age < 13)
            const Card(
              margin: EdgeInsets.only(top: 12),
              child: ListTile(
                leading: Icon(Icons.water_drop_outlined),
                title: Text('Drink water when you\'re thirsty, and more when it\'s hot or you\'ve been running about.'),
              ),
            ),
          if (!bodyTools && p.age >= 13)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                p.age < 18
                    ? 'Weight and body-fat tools are for adults. Growing bodies need age charts from a doctor.'
                    : 'Weight and body-fat tools are hidden because you chose not to see body numbers. '
                          'You can change that in your profile.',
                style: text.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.title, required this.subtitle, required this.children});
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 12),
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class _Source extends StatelessWidget {
  const _Source(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

/// A number field that calls [onChanged] with a parsed value (or null).
class _Num extends StatelessWidget {
  const _Num({required this.label, required this.initial, required this.onChanged, this.suffix});
  final String label;
  final String initial;
  final String? suffix;
  final void Function(double?) onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextFormField(
      initialValue: initial,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, suffixText: suffix, border: const OutlineInputBorder()),
      onChanged: (v) => onChanged(double.tryParse(v.replaceAll(',', '.'))),
    ),
  );
}

String _n(double v) => v.toStringAsFixed(v >= 100 ? 0 : 1);

class _HeartZonesTool extends StatelessWidget {
  const _HeartZonesTool({required this.age});
  final int age;

  @override
  Widget build(BuildContext context) => _Tool(
    icon: Icons.favorite_border,
    title: 'Heart rate zones',
    subtitle: 'Estimated maximum ${maxHeartRate(age)} beats a minute',
    children: [
      for (final z in heartZones(age))
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(z.name),
          subtitle: Text(z.feel),
          trailing: Text('${z.low}–${z.high}'),
        ),
      const _Source(
        'Maximum heart rate from 208 − 0.7 × age (Tanaka, 2001). Real maximums vary by 10 or more beats. '
        'Heart medicines such as beta blockers change these numbers: ask your doctor.',
      ),
    ],
  );
}

class _WaterTool extends StatelessWidget {
  const _WaterTool({required this.sex});
  final Sex sex;

  @override
  Widget build(BuildContext context) {
    final l = sex == Sex.other ? '2.0 to 2.5' : waterLitres(sex).toStringAsFixed(1);
    return _Tool(
      icon: Icons.water_drop_outlined,
      title: 'Water',
      subtitle: 'About $l litres a day from drinks and food',
      children: const [
        Text('Most of it (about 4 in 5 parts) comes from drinks. Have more in hot weather and when you exercise.'),
        _Source(
          'European Food Safety Authority adequate intake for adults: 2.0 L a day for women, 2.5 L for men. '
          'If you have heart or kidney problems, follow your doctor\'s fluid advice.',
        ),
      ],
    );
  }
}

class _OneRepMaxTool extends StatefulWidget {
  @override
  State<_OneRepMaxTool> createState() => _OneRepMaxToolState();
}

class _OneRepMaxToolState extends State<_OneRepMaxTool> {
  double? _w;
  double? _reps;

  @override
  Widget build(BuildContext context) {
    final r = _reps?.round();
    final max = _w != null && r != null && r >= 1 && r <= 12 ? oneRepMax(_w!, r) : null;
    return _Tool(
      icon: Icons.fitness_center,
      title: 'One-rep max',
      subtitle: 'Estimate your strongest single lift without testing it',
      children: [
        _Num(label: 'Weight lifted', initial: '', suffix: 'kg', onChanged: (v) => setState(() => _w = v)),
        _Num(label: 'Clean reps (1 to 12)', initial: '', onChanged: (v) => setState(() => _reps = v)),
        if (max != null) ...[
          const SizedBox(height: 12),
          Text('About ${_n(max)} kg', style: Theme.of(context).textTheme.titleLarge),
          for (final (pct, reps) in [(0.85, '5'), (0.75, '8 to 10'), (0.65, '12 to 15')])
            Text('${(pct * 100).round()}%: ${_n(max * pct)} kg (good for about $reps reps)'),
        ],
        const _Source(
          'Epley formula: weight × (1 + reps ÷ 30). Most accurate for 2 to 10 reps. '
          'You don\'t need to lift your maximum: train with the lighter numbers.',
        ),
      ],
    );
  }
}

class _CaloriesTool extends StatelessWidget {
  const _CaloriesTool({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final rest = restingCalories(profile);
    final (plo, phi) = proteinRange(profile.weightKg);
    return _Tool(
      icon: Icons.local_fire_department_outlined,
      title: 'Daily calories and protein',
      subtitle: 'About ${(rest * activityFactor(profile.daysPerWeek)).round()} kcal a day to stay the same weight',
      children: [
        for (final (label, f) in [
          ('Mostly sitting, little exercise', 1.2),
          ('Exercise 1 to 2 days a week', 1.375),
          ('Exercise 3 to 5 days a week', 1.55),
          ('Hard exercise 6 to 7 days a week', 1.725),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(label),
            trailing: Text('${(rest * f).round()} kcal'),
          ),
        Text('Protein: about $plo to $phi g a day (the higher end if you do strength training).'),
        const _Source(
          'Resting energy from the Mifflin-St Jeor equation using your profile, times a standard activity factor. '
          'Protein 0.8 to 1.6 g per kg. Not for pregnancy or medical diets.',
        ),
      ],
    );
  }
}

class _BmiTool extends StatefulWidget {
  const _BmiTool({required this.profile});
  final Profile profile;

  @override
  State<_BmiTool> createState() => _BmiToolState();
}

class _BmiToolState extends State<_BmiTool> {
  late double? _h = widget.profile.heightCm;
  late double? _w = widget.profile.weightKg;

  @override
  Widget build(BuildContext context) {
    final v = _h != null && _w != null && _h! > 50 ? bmi(_w!, _h!) : null;
    final range = _h != null && _h! > 50 ? healthyWeightRange(_h!) : null;
    return _Tool(
      icon: Icons.straighten,
      title: 'BMI and healthy weight range',
      subtitle: 'A rough screening number, not a verdict',
      children: [
        _Num(
          label: 'Height',
          initial: _n(widget.profile.heightCm),
          suffix: 'cm',
          onChanged: (x) => setState(() => _h = x),
        ),
        _Num(
          label: 'Weight',
          initial: _n(widget.profile.weightKg),
          suffix: 'kg',
          onChanged: (x) => setState(() => _w = x),
        ),
        if (v != null) ...[
          const SizedBox(height: 12),
          Text('BMI ${v.toStringAsFixed(1)}: ${bmiCategory(v)}', style: Theme.of(context).textTheme.titleMedium),
        ],
        if (range != null) Text('Healthy BMI range at this height: ${_n(range.$1)} to ${_n(range.$2)} kg.'),
        const _Source(
          'WHO adult categories. BMI doesn\'t tell muscle from fat, and healthy ranges differ by ethnicity '
          '(for example, many Asian health bodies use 23 as the upper healthy limit). Waist size and fitness matter too.',
        ),
      ],
    );
  }
}

class _BodyFatTool extends StatefulWidget {
  const _BodyFatTool({required this.profile});
  final Profile profile;

  @override
  State<_BodyFatTool> createState() => _BodyFatToolState();
}

class _BodyFatToolState extends State<_BodyFatTool> {
  late Sex _formula = widget.profile.sex == Sex.male ? Sex.male : Sex.female;
  double? _waist;
  double? _neck;
  double? _hip;

  @override
  Widget build(BuildContext context) {
    final bf = _waist != null && _neck != null
        ? navyBodyFat(sex: _formula, heightCm: widget.profile.heightCm, waistCm: _waist!, neckCm: _neck!, hipCm: _hip)
        : null;
    return _Tool(
      icon: Icons.accessibility_new,
      title: 'Body fat estimate',
      subtitle: 'From a tape measure',
      children: [
        if (widget.profile.sex == Sex.other)
          SegmentedButton<Sex>(
            segments: const [
              ButtonSegment(value: Sex.male, label: Text('Formula A (waist, neck)')),
              ButtonSegment(value: Sex.female, label: Text('Formula B (+ hips)')),
            ],
            selected: {_formula},
            onSelectionChanged: (s) => setState(() => _formula = s.first),
          ),
        _Num(
          label: 'Waist, at the belly button',
          initial: '',
          suffix: 'cm',
          onChanged: (v) => setState(() => _waist = v),
        ),
        _Num(
          label: 'Neck, just below the Adam\'s apple',
          initial: '',
          suffix: 'cm',
          onChanged: (v) => setState(() => _neck = v),
        ),
        if (_formula == Sex.female)
          _Num(label: 'Hips, widest point', initial: '', suffix: 'cm', onChanged: (v) => setState(() => _hip = v)),
        if (bf != null && bf > 2 && bf < 70) ...[
          const SizedBox(height: 12),
          Text('About ${bf.toStringAsFixed(0)}% body fat', style: Theme.of(context).textTheme.titleMedium),
        ] else if (_waist != null && _neck != null && (_formula == Sex.male || _hip != null))
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('Check the measurements: they don\'t add up.')),
        const _Source(
          'US Navy tape method (Hodgdon and Beckett, 1984). Usually within 3 to 4% of lab tests. '
          'Measure at the same time of day to track changes.',
        ),
      ],
    );
  }
}

/// Plate calculator and warm-up sets for barbell or loadable dumbbell training.
class _PlateTool extends StatefulWidget {
  const _PlateTool();

  @override
  State<_PlateTool> createState() => _PlateToolState();
}

class _PlateToolState extends State<_PlateTool> {
  double? _target = 60;
  double? _bar = 20;

  @override
  Widget build(BuildContext context) {
    final target = _target;
    final bar = _bar ?? 0;
    final (plates, made) = target == null ? (const <double>[], 0.0) : platesPerSide(target, barKg: bar);
    return _Tool(
      icon: Icons.fitness_center,
      title: 'Plate calculator and warm-up',
      subtitle: 'Which plates go on each side, and lighter sets to start with',
      children: [
        _Num(
          label: 'Weight you want to lift',
          initial: '60',
          suffix: 'kg',
          onChanged: (v) => setState(() => _target = v),
        ),
        _Num(label: 'Bar or handle weight', initial: '20', suffix: 'kg', onChanged: (v) => setState(() => _bar = v)),
        if (target != null) ...[
          const SizedBox(height: 12),
          Text(
            plates.isEmpty ? 'Just the bar.' : 'Each side: ${plates.map(_n).join(' + ')} kg',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if ((made - target).abs() > 0.01) Text('That makes ${_n(made)} kg, the closest with standard plates.'),
          const SizedBox(height: 8),
          Text('Warm-up sets first', style: Theme.of(context).textTheme.titleSmall),
          for (final (kg, reps) in warmUpRamp(target)) Text('${_n(kg < bar ? bar : kg)} kg × $reps'),
          const _Source('Warm-ups ramp up to your working weight and don\'t count toward your sets or records.'),
        ],
      ],
    );
  }
}

/// Adults only. Plain facts, no brands, nothing sold. Food first.
class _SupplementsCard extends StatelessWidget {
  const _SupplementsCard();

  static const _points = [
    ('Food first', 'Most people get what they need from meals. Protein powder is just a handy food, not magic.'),
    (
      'Vitamin D',
      'UK advice: think about 10 micrograms a day from October to March. All year if you\'re rarely outdoors, '
          'cover most of your skin outside, or have dark skin. No more than 100 micrograms (4,000 IU) a day.',
    ),
    (
      'Creatine',
      'The most studied supplement for strength training. Ask a doctor or pharmacist first if you have kidney '
          'problems, are pregnant, or take regular medicines.',
    ),
    ('Skip', '"Fat burners" and anything promising fast muscle or weight loss. Some contain banned or harmful drugs.'),
  ];

  @override
  Widget build(BuildContext context) => _Tool(
    icon: Icons.medication_outlined,
    title: 'Supplements: what\'s worth knowing',
    subtitle: 'Adults only. Nothing here is sold or sponsored',
    children: [
      for (final (h, t) in _points)
        ListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(h), subtitle: Text(t)),
      const _Source(
        'Vitamin D: NHS (nhs.uk, vitamins and minerals). Other countries may advise differently. Talk to a '
        'pharmacist before starting anything new, especially with health conditions or medicines.',
      ),
    ],
  );
}
