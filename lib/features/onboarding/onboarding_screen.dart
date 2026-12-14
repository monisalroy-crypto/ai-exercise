import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/conditions.dart';
import '../../domain/models.dart';
import '../../domain/safety.dart';
import '../../domain/safety_screen.dart';
import '../../state/providers.dart';
import 'labels.dart';

/// Step-by-step profile setup: basics, goal, safety screen, conditions.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.editProfileId, this.addChild = false});

  final String? editProfileId;
  final bool addChild;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  final _formKey = GlobalKey<FormState>();

  late String _id;
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _custom = TextEditingController();
  Sex _sex = Sex.female;
  Goal _goal = Goal.generalFitness;
  int _days = 3;
  Set<Equipment> _equipment = {Equipment.none};
  Map<String, bool> _safety = {};
  Set<String> _conditions = {};
  List<String> _customConditions = [];
  Set<BodyArea> _physio = {};
  bool _simple = false;
  bool _simpleTouched = false; // the person has set simple mode themselves
  bool _seated = false;
  bool _noNumbers = false;
  bool _pauseDeficit = false;
  bool _safeMode = false;
  Map<String, bool> _fall = {};
  final _why = TextEditingController();
  final _when = TextEditingController();
  final _where = TextEditingController();
  final _anchor = TextEditingController();
  final _backup = TextEditingController();

  @override
  void initState() {
    super.initState();
    _id = uuid.v4();
    final existing = widget.editProfileId == null
        ? null
        : ref.read(profilesProvider).where((p) => p.id == widget.editProfileId).firstOrNull;
    if (existing != null) {
      _id = existing.id;
      _name.text = existing.name;
      _age.text = '${existing.age}';
      _height.text = existing.heightCm.toStringAsFixed(0);
      _weight.text = existing.weightKg.toStringAsFixed(1);
      _sex = existing.sex;
      _goal = existing.goal;
      _days = existing.daysPerWeek;
      _equipment = {...existing.equipment};
      _safety = {...existing.safetyAnswers};
      _conditions = {...existing.conditionIds};
      _customConditions = [...existing.customConditions];
      _physio = {...existing.physioAreas};
      _simple = existing.simpleMode;
      _seated = existing.seatedOnly;
      _noNumbers = existing.noNumbers;
      _pauseDeficit = existing.pauseDeficit;
      _fall = {...existing.fallAnswers};
      _why.text = existing.why;
      _when.text = existing.actionPlan.when;
      _where.text = existing.actionPlan.where;
      _anchor.text = existing.actionPlan.anchor;
      _backup.text = existing.actionPlan.backup;
      _safeMode = existing.safeMode;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _age, _height, _weight, _custom, _why, _when, _where, _anchor, _backup]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isEdit => widget.editProfileId != null;

  Future<void> _finish() async {
    final age = int.parse(_age.text);
    final profile = Profile(
      id: _id,
      name: _name.text.trim(),
      age: age,
      sex: _sex,
      heightCm: double.parse(_height.text),
      weightKg: double.parse(_weight.text),
      goal: _goal,
      daysPerWeek: _days,
      equipment: _equipment,
      conditionIds: _conditions,
      customConditions: _customConditions,
      physioAreas: _physio,
      safetyAnswers: _safety,
      simpleMode: _simple || age < 13,
      seatedOnly: _seated,
      noNumbers: _noNumbers,
      pauseDeficit: _pauseDeficit,
      parentManaged: widget.addChild || age < 13,
      why: _why.text.trim(),
      actionPlan: ActionPlan(
        when: _when.text.trim(),
        where: _where.text.trim(),
        anchor: _anchor.text.trim(),
        backup: _backup.text.trim(),
      ),
      safeMode: _safeMode,
      fallAnswers: age >= 65 ? _fall : const {},
    );
    await ref.read(profilesProvider.notifier).upsert(profile);
    await ref.read(activeProfileIdProvider.notifier).set(profile.id);
    if (mounted) context.go('/');
  }

  void _next() {
    if (_step == 0 && !(_formKey.currentState?.validate() ?? false)) return;
    // From 65 the easy-to-read look starts with simple mode on; the switch can still turn it off.
    if (_step == 0 && widget.editProfileId == null && !_simpleTouched && (int.tryParse(_age.text) ?? 0) >= 65) {
      _simple = true;
    }
    if (_step == 2) {
      final left = unansweredSafety(_safety).length;
      if (left > 0) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Please answer ${left == 1 ? 'the last question' : 'all $left questions'} first.')),
          );
        return;
      }
    }
    if (_step < 4) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isEdit
        ? 'Edit profile'
        : widget.addChild
        ? 'Add a child profile'
        : 'Set up your profile';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: _step > 0
            ? IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _step--))
            : (context.canPop() ? const BackButton() : null),
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(value: (_step + 1) / 5),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: switch (_step) {
                  0 => _basics(),
                  1 => _goals(),
                  2 => _safetyStep(),
                  3 => _conditionsStep(),
                  _ => _whyStep(),
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _next, child: Text(_step < 4 ? 'Next' : 'Build my plan')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _basics() {
    String? number(String? v, double min, double max) {
      final n = double.tryParse(v ?? '');
      if (n == null || n < min || n > max) return 'Enter a number from ${min.toInt()} to ${max.toInt()}';
      return null;
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Text('About you', style: Theme.of(context).textTheme.headlineSmall),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
          ),
          TextFormField(
            controller: _age,
            decoration: const InputDecoration(labelText: 'Age'),
            keyboardType: TextInputType.number,
            validator: (v) => number(v, 5, 110),
          ),
          SegmentedButton<Sex>(
            segments: const [
              ButtonSegment(value: Sex.female, label: Text('Female')),
              ButtonSegment(value: Sex.male, label: Text('Male')),
              ButtonSegment(value: Sex.other, label: Text('Other')),
            ],
            selected: {_sex},
            onSelectionChanged: (s) => setState(() => _sex = s.first),
          ),
          TextFormField(
            controller: _height,
            decoration: const InputDecoration(labelText: 'Height (cm)'),
            keyboardType: TextInputType.number,
            validator: (v) => number(v, 80, 230),
          ),
          TextFormField(
            controller: _weight,
            decoration: const InputDecoration(labelText: 'Weight (kg)'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) => number(v, 15, 300),
          ),
        ],
      ),
    );
  }

  Widget _goals() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your goal', style: Theme.of(context).textTheme.headlineSmall),
        RadioGroup<Goal>(
          groupValue: _goal,
          onChanged: (g) => setState(() => _goal = g!),
          child: Column(
            children: [for (final g in Goal.values) RadioListTile<Goal>(value: g, title: Text(goalLabel(g)))],
          ),
        ),
        const SizedBox(height: 16),
        Text('Workout days per week: $_days', style: Theme.of(context).textTheme.titleMedium),
        Slider(
          value: _days.toDouble(),
          min: 1,
          max: 6,
          divisions: 5,
          label: '$_days',
          onChanged: (v) => setState(() => _days = v.round()),
        ),
        const SizedBox(height: 16),
        Text('What do you have at home?', style: Theme.of(context).textTheme.titleMedium),
        const Text('Pick everything you have. No equipment is fine too: the plan works with your body weight.'),
        Wrap(
          spacing: 8,
          children: [
            for (final e in Equipment.values.where((e) => e != Equipment.none))
              FilterChip(
                label: Text(equipmentLabel(e)),
                selected: _equipment.contains(e),
                onSelected: (on) => setState(() {
                  on ? _equipment.add(e) : _equipment.remove(e);
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: const Text('Simple mode'),
          subtitle: const Text('Bigger buttons and fewer choices. Good for children and older adults.'),
          value: _simple,
          onChanged: (v) => setState(() {
            _simple = v;
            _simpleTouched = true;
          }),
        ),
        SwitchListTile(
          title: const Text('Seated exercises only'),
          subtitle: const Text('Every exercise done sitting on a chair. For anyone who finds standing hard.'),
          value: _seated,
          onChanged: (v) => setState(() => _seated = v),
        ),
        SwitchListTile(
          title: const Text('Hide calories and weight'),
          subtitle: const Text(
            'Food is shown as a balanced plate instead of numbers. Choose this if numbers make you anxious '
            'or you have had an eating disorder.',
          ),
          value: _noNumbers,
          onChanged: (v) => setState(() => _noNumbers = v),
        ),
      ],
    );
  }

  Widget _safetyStep() {
    final result = evaluateSafety(_safety);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Health check', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Answer every question honestly, yes or no. This keeps your plan safe. Your answers stay on this phone.',
        ),
        const SizedBox(height: 8),
        for (final q in safetyQuestions)
          _YesNo(
            key: ValueKey('safety_${q.id}'),
            question: q.text,
            value: _safety[q.id],
            onChanged: (v) => setState(() => _safety[q.id] = v),
          ),
        if ((int.tryParse(_age.text) ?? 0) >= 65) ...[
          const SizedBox(height: 16),
          Text('Balance and falls', style: Theme.of(context).textTheme.titleMedium),
          for (final q in fallQuestions)
            SwitchListTile(
              title: Text(q.text),
              value: _fall[q.id] ?? false,
              onChanged: (v) => setState(() => _fall[q.id] = v),
            ),
          if (atFallRisk(_fall))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'We\'ll add balance training to every session to help prevent falls. '
                'It\'s also worth mentioning this to your doctor or physiotherapist.',
              ),
            ),
        ],
        if (result.anyYes && result.unanswered == 0)
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(padding: const EdgeInsets.all(16), child: Text(result.message)),
          ),
      ],
    );
  }

  Widget _conditionsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Conditions and injuries', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('Pick anything that applies. We leave out exercises that could make it worse.'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final c in conditions)
              FilterChip(
                label: Text(c.label),
                selected: _conditions.contains(c.id),
                onSelected: (on) => setState(() {
                  on ? _conditions.add(c.id) : _conditions.remove(c.id);
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _custom,
          decoration: InputDecoration(
            labelText: 'Something else? Type it here',
            suffixIcon: IconButton(
              tooltip: 'Add',
              icon: const Icon(Icons.add),
              onPressed: () {
                final t = _custom.text.trim();
                if (t.isEmpty) return;
                setState(() {
                  _customConditions.add(t);
                  _custom.clear();
                });
              },
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final c in _customConditions)
              InputChip(label: Text(c), onDeleted: () => setState(() => _customConditions.remove(c))),
          ],
        ),
        if (_customConditions.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'We can\'t adjust the plan automatically for conditions you type. '
              'Check with your doctor or physiotherapist which moves to avoid.',
            ),
          ),
        const SizedBox(height: 16),
        Text('Physiotherapy areas', style: Theme.of(context).textTheme.titleMedium),
        const Text('Add daily physio moves for these areas.'),
        Wrap(
          spacing: 8,
          children: [
            for (final a in BodyArea.values)
              FilterChip(
                label: Text(areaLabel(a)),
                selected: _physio.contains(a),
                onSelected: (on) => setState(() {
                  on ? _physio.add(a) : _physio.remove(a);
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _whyStep() {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text('Your reason and your plan', style: text.headlineSmall),
        const Text(
          'People who know their "why" and plan exactly when they\'ll exercise are more likely to keep going. All optional.',
        ),
        TextField(
          controller: _why,
          decoration: const InputDecoration(
            labelText: 'Why do you want to exercise?',
            hintText: 'e.g. To keep up with my grandchildren',
          ),
          textCapitalization: TextCapitalization.sentences,
        ),
        Text('When and where will you do it?', style: text.titleMedium),
        TextField(
          controller: _when,
          decoration: const InputDecoration(labelText: 'When', hintText: 'e.g. Tuesday and Friday, 7am'),
        ),
        TextField(
          controller: _where,
          decoration: const InputDecoration(labelText: 'Where', hintText: 'e.g. living room'),
        ),
        TextField(
          controller: _anchor,
          decoration: const InputDecoration(labelText: 'Straight after', hintText: 'e.g. my morning coffee'),
        ),
        TextField(
          controller: _backup,
          decoration: const InputDecoration(
            labelText: 'Backup plan for a bad day',
            hintText: 'e.g. do a 1-minute exercise snack',
          ),
        ),
      ],
    );
  }
}

/// One health question with Yes and No buttons. Nothing is picked until the person answers, so a skipped
/// question is never read as "no".
class _YesNo extends StatelessWidget {
  const _YesNo({super.key, required this.question, required this.value, required this.onChanged});
  final String question;
  final bool? value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(question, style: Theme.of(context).textTheme.bodyLarge),
          SegmentedButton<bool>(
            emptySelectionAllowed: true,
            showSelectedIcon: true,
            segments: const [
              ButtonSegment(value: true, label: Text('Yes')),
              ButtonSegment(value: false, label: Text('No')),
            ],
            selected: {?value},
            onSelectionChanged: (s) {
              if (s.isNotEmpty) onChanged(s.first);
            },
          ),
        ],
      ),
    );
  }
}
